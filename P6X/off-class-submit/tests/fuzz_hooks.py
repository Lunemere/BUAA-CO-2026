#!/usr/bin/env python3
"""Random differential test of the exam hooks (DExt / ALU SetDest / MExt).

The script copies the RTL into a temporary directory, adds four instructions through the hooks
exactly as 加指令手册.md section 10 shows, and compares GRF/DM write streams against a Python model:

  asbj rs, rt, imm16   opcode 110111   2026 P6X question 1, D-stage hook (DExt)
  lwdr rt, imm16(rs)   opcode 011011   2026 P6X question 2, M-stage destination (MExt)
  sumd rs, rt          opcode 111010   practice: rs+rt written to $(16 + sum[3:0]), E-stage destination
  swz  rt, imm16(rs)   opcode 111011   practice: store only if the old memory word is 0 (MExt StoreOK)

    python3 tests/fuzz_hooks.py              # 200 random programs
    python3 tests/fuzz_hooks.py --seeds 1000
    python3 tests/fuzz_hooks.py --live       # your RTL already has these four instructions: do not patch

The working RTL is never modified.
"""
from pathlib import Path
import argparse
import random
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ['mips.v', 'PC.v', 'NPC.v', 'IM.v', 'GRF.v', 'EXT.v',
           'Controller.v', 'ALU.v', 'DM.v', 'Hazard.v', 'DExt.v', 'MExt.v']
M32 = 0xffffffff
BASE = 0x3000
NWORDS = 1500
STEPS = 2000
OPCODES = {'ori': 0x0d, 'lui': 0x0f, 'lw': 0x23, 'sw': 0x2b, 'beq': 0x04,
           'asbj': 0x37, 'lwdr': 0x1b, 'sumd': 0x3a, 'swz': 0x3b}

# ---------------------------------------------------------------- RTL patches (same as the manual)
PATCHES = {
    'Defines.vh': [('`endif', """`define DOP_ASBJ 3'd1
`define MOP_LWDR 3'd1
`define MOP_SWZ  3'd2
`define ALU_SUMD 5'd20

`endif""")],
    'Controller.v': [
        ("    wire IsJal = (OpCode == 6'b000011);\n", """    wire IsJal = (OpCode == 6'b000011);
    wire IsAsbj = (OpCode == 6'b110111);
    wire IsLwdr = (OpCode == 6'b011011);
    wire IsSumd = (OpCode == 6'b111010);
    wire IsSwz  = (OpCode == 6'b111011);
"""),
        ("    end\nendmodule", """        else if (IsAsbj) begin // asbj rs, rt, imm16: everything happens in D (DExt)
            TuseRs = `USE_D;
            RegAddr = rt;
            ResultSel = `RESULT_EARLY;
            DOp = `DOP_ASBJ;
        end
        else if (IsLwdr) begin // lwdr rt, imm16(rs): destination decided by memory data in M
            TuseRs = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            ResultSel = `RESULT_MEM;
            DestWhen = `DEST_M;
            LateLo = 5'd16;
            LateHi = 5'd31;
            MOp = `MOP_LWDR;
        end
        else if (IsSumd) begin // sumd rs, rt: destination decided by the ALU result in E
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_SUMD;
            ResultSel = `RESULT_ALU;
            DestWhen = `DEST_E;
            LateLo = 5'd16;
            LateHi = 5'd31;
        end
        else if (IsSwz) begin // swz rt, imm16(rs): store only when the old word is zero
            TuseRs = `USE_E;
            TuseRt = `USE_M;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemWr = 1'b1;
            MOp = `MOP_SWZ;
        end
    end
endmodule""")],
    'DExt.v': [
        ("    always @(*) begin\n        Jump = 1'b0;", """    wire [31:0] AsbjShifted = $signed(Rs) >>> imm16[4:0];

    always @(*) begin
        Jump = 1'b0;"""),
        ("            default: ;", """            `DOP_ASBJ: begin
                if ($signed(AsbjShifted) < $signed(SignImm)) begin
                    SetData = 1'b1;
                    Data = AsbjShifted;
                    Jump = 1'b1;
                    NextPC = BranchPC;
                end
                else if (AsbjShifted == SignImm) begin
                    WriteOK = 1'b0;
                    ClearSlot = 1'b1;          // Jump stays 0: continue at PC + 8
                end
                else begin
                    SetData = 1'b1;
                    Data = Rs << imm16[4:0];
                    Jump = 1'b1;
                    NextPC = PC4 - {SignImm[29:0], 2'b00};
                end
            end
            default: ;""")],
    'ALU.v': [("            default: begin end", """            `ALU_SUMD: begin
                result = operand1 + operand2;
                SetDest = 1'b1;
                Dest = {1'b1, result[3:0]};
            end
            default: begin end""")],
    'MExt.v': [("            default: ;", """            `MOP_LWDR: begin
                SetDest = 1'b1;
                Dest = ((rt + MemData[4:0]) % 16) + 16;
            end
            `MOP_SWZ: StoreOK = (MemData == 32'd0);
            default: ;""")],
}


def patch(dest):
    for name, edits in PATCHES.items():
        path = dest / name
        code = path.read_text()
        for old, new in edits:
            assert code.count(old) == 1, f'{name}: anchor not found once: {old[:40]!r}'
            code = code.replace(old, new)
        path.write_text(code)


# ---------------------------------------------------------------- programs and reference model
def s32(x):
    return x - (1 << 32) if x & 0x80000000 else x


def sx16(i):
    return i - 0x10000 if i & 0x8000 else i


def encode(ins):
    op = ins[0]
    if op == 'nop':
        return 0
    if op in ('add', 'sub'):
        rd, rs, rt = ins[1:]
        return (rs << 21) | (rt << 16) | (rd << 11) | (0x20 if op == 'add' else 0x22)
    rs, rt, imm = ins[1:]
    return (OPCODES[op] << 26) | (rs << 21) | (rt << 16) | (imm & 0xffff)


def generate(seed):
    r = random.Random(seed)
    data = [4, 5, 6, 7] + list(range(16, 32))   # lwdr/sumd write 16..31, so read them often
    addr = [1, 2, 3]                             # written only by ori $k, $0, small aligned address
    prog = [('ori', 0, k, r.randrange(16) * 4) for k in addr]
    for k in data:
        prog.append(('ori', 0, k, r.randrange(1 << 16)) if r.random() < .5 else ('lui', 0, k, r.randrange(1 << 16)))
    lo, hi = BASE + 4 * len(prog), BASE + 4 * (NWORDS - 4)
    while len(prog) < NWORDS - 2:
        pc = BASE + 4 * len(prog)
        pick = hi_reg = None
        ops = ['add', 'sub', 'ori', 'lui', 'lw', 'sw', 'nop', 'lwdr', 'lwdr', 'sumd', 'sumd', 'swz']
        if prog[-1][0] not in ('beq', 'asbj'):   # no control transfer in a delay slot
            ops += ['beq', 'asbj', 'asbj']
        op = r.choice(ops)
        d0 = data + [0]
        if prog[-1][0] in ('lwdr', 'sumd') and r.random() < 0.6:
            # Read a register the late writer may have written, at each use stage (D/E/M).
            hi_reg = r.choice(range(16, 32))
            if r.random() < 0.4 and prog[-1][2] >= 16:
                hi_reg = prog[-1][2]            # lwdr's own rt field: a guess that may be wrong
            pick = r.choice(['add', 'add', 'beq', 'asbj', 'sw', 'gap'])
            if pick == 'add':
                prog.append(('add', r.choice(data[:4]), hi_reg, r.choice(d0)))
                continue
            if pick == 'sw':
                prog.append(('sw', r.choice(addr + [0]), hi_reg, r.randrange(16) * 4))
                continue
            if pick == 'gap':
                prog.append(('nop',))
                prog.append(('add', r.choice(data[:4]), hi_reg, 0))
                continue
            op = pick
        if op in ('add', 'sub'):
            prog.append((op, r.choice(data), r.choice(d0), r.choice(d0)))
        elif op == 'sumd':
            prog.append(('sumd', r.choice(d0), r.choice(d0), 0))
        elif op == 'ori':
            if r.random() < 0.1:
                prog.append(('ori', 0, r.choice(addr), r.randrange(16) * 4))
            else:
                prog.append(('ori', r.choice(d0), r.choice(data), r.choice([r.randrange(1 << 16), r.randrange(40)])))
        elif op == 'lui':
            prog.append(('lui', 0, r.choice(data), r.randrange(1 << 16)))
        elif op in ('lw', 'lwdr'):
            rt = r.choice(data)
            if op == 'lwdr' and r.random() < 0.3:
                prog.append(('ori', 0, rt, r.randrange(1 << 16)))   # older writer of the same number
            prog.append((op, r.choice(addr + [0]), rt, r.randrange(16) * 4))
        elif op in ('sw', 'swz'):
            prog.append((op, r.choice(addr + [0]), 0 if r.random() < 0.3 else r.choice(d0), r.randrange(16) * 4))
        elif op == 'nop':
            prog.append(('nop',))
        else:  # beq / asbj
            # Keep execution moving forward: beq only jumps forward; asbj jumps back only when
            # shifted > limit, and with rt == rs every backward pass shifts rs left until it drops below limit.
            src = hi_reg if op == pick else r.choice(d0)
            if op == 'beq':
                off, rt = r.randrange(1, 13), r.choice(d0)
            else:
                off = r.choice([r.randrange(1, 13), r.randrange(1, 13), 0])
                rt = src if off else r.choice(d0)   # off == 0: both targets are PC + 4
            if not all(lo <= t < hi for t in (pc + 4 + off * 4, pc + 4 - off * 4)):
                off = 0
            prog.append((op, src, rt, off))
    prog += [('beq', 0, 0, -1), ('nop',)]
    return prog


def reference(prog):
    g, mem, gw, mw = [0] * 32, {}, [], []

    def write(pc, k, v):
        if k:
            g[k] = v & M32
            gw.append((pc, k, v & M32))
    pc, npc = BASE, BASE + 4
    for _ in range(STEPS):
        idx = (pc - BASE) // 4
        if not 0 <= idx < len(prog):
            break
        ins = prog[idx]
        op, nxt, clear = ins[0], npc + 4, False
        if op in ('add', 'sub'):
            rd, rs, rt = ins[1:]
            write(pc, rd, g[rs] + g[rt] if op == 'add' else g[rs] - g[rt])
        elif op != 'nop':
            rs, rt, imm = ins[1:]
            imm &= 0xffff
            se = sx16(imm)
            a = (g[rs] + se) & M32
            if op == 'ori':
                write(pc, rt, g[rs] | imm)
            elif op == 'lui':
                write(pc, rt, imm << 16)
            elif op == 'lw':
                write(pc, rt, mem.get(a, 0))
            elif op == 'lwdr':
                d = mem.get(a, 0)
                write(pc, ((rt + (d & 31)) % 16) + 16, d)
            elif op == 'sumd':
                s = (g[rs] + g[rt]) & M32
                write(pc, 16 + (s & 15), s)
            elif op == 'sw' or (op == 'swz' and mem.get(a, 0) == 0):
                mem[a] = g[rt]
                mw.append((pc, a, g[rt]))
            elif op == 'beq':
                if g[rs] == g[rt]:
                    nxt = (pc + 4 + se * 4) & M32
            elif op == 'asbj':
                sh = imm & 31
                shifted = s32(g[rs]) >> sh
                if shifted < se:
                    write(pc, rt, shifted)
                    nxt = (pc + 4 + se * 4) & M32
                elif shifted == se:
                    clear = True
                else:
                    write(pc, rt, g[rs] << sh)
                    nxt = (pc + 4 - se * 4) & M32
        pc, npc = (npc + 4, npc + 8) if clear else (npc, nxt)
    return gw, mw


TB = """`timescale 1ns / 1ps
module tb_fuzz;
    reg clk = 0, reset = 1;
    mips uut(.clk(clk), .reset(reset));
    always #5 clk = ~clk;
    initial begin repeat (2) @(negedge clk); reset = 0; #%d; $finish; end
endmodule
""" % (STEPS * 3 * 10 + 1000)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--seeds', type=int, default=200)
    ap.add_argument('--live', action='store_true', help='do not patch: test the RTL as it is')
    args = ap.parse_args()
    iverilog, vvp = shutil.which('iverilog'), shutil.which('vvp')
    if not iverilog or not vvp:
        raise SystemExit('iverilog/vvp not found in PATH')
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for name in SOURCES + ['Defines.vh']:
            shutil.copy2(ROOT / name, work / name)
        if not args.live:
            patch(work)
        (work / 'tb_fuzz.v').write_text(TB)
        res = subprocess.run([iverilog, '-g2005', '-I', str(work), '-s', 'tb_fuzz', '-o', str(work / 'a.out'),
                              str(work / 'tb_fuzz.v')] + [str(work / n) for n in SOURCES],
                             cwd=work, capture_output=True, text=True)
        if res.returncode:
            raise SystemExit(res.stdout + res.stderr)
        fails = 0
        for seed in range(args.seeds):
            prog = generate(seed)
            (work / 'code.txt').write_text(''.join('%08x\n' % encode(p) for p in prog))
            gw, mw = reference(prog)
            out = subprocess.run([vvp, '-n', 'a.out'], cwd=work, capture_output=True, text=True).stdout
            sg = [(int(a, 16), int(b), int(c, 16)) for a, b, c in
                  re.findall(r'@([0-9a-f]+): \$\s*(\d+) <= ([0-9a-f]+)', out)]
            sm = [(int(a, 16), int(b, 16), int(c, 16)) for a, b, c in
                  re.findall(r'@([0-9a-f]+): \*([0-9a-f]+) <= ([0-9a-f]+)', out)]
            for kind, want, got in (('GRF', gw, sg), ('DM', mw, sm)):
                bad = next((j for j, w in enumerate(want) if j >= len(got) or got[j] != w), None)
                if bad is None:
                    continue
                fails += 1
                w = want[bad]
                print(f'seed {seed}: {kind} write #{bad}: expected pc={w[0]:08x} {w[1:]}, '
                      f'got {got[bad] if bad < len(got) else "nothing"}')
                p = (w[0] - BASE) // 4
                for k in range(max(0, p - 6), p + 1):
                    print(f'    {BASE + 4 * k:08x}  {prog[k]}')
                break
            if fails >= 5:
                break
        total = seed + 1
        print(f'{"Accepted" if not fails else "FAILED"}: {total - fails}/{total} random programs '
              f'(asbj, lwdr, sumd, swz{" — live RTL" if args.live else " via hooks"})')
        raise SystemExit(1 if fails else 0)


if __name__ == '__main__':
    main()
