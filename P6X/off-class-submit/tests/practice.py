#!/usr/bin/env python3
"""Self-check for the mock exam problems in P6X/模拟第二场.md.

    python3 tests/practice.py pmaxb              # test YOUR RTL (working directory, unmodified)
    python3 tests/practice.py pmaxb --seeds 300
    python3 tests/practice.py --list

For every random program the script compares
  1. the GRF and DM write streams with a Python model of the instruction set, and
  2. the cycle count with a standard pipeline-timing model (stall in D by Tuse/Tnew,
     possible late destinations = exactly the set given in the problem).
More cycles than the model is reported as a failure: the course judge rejects slow CPUs.

Only one new instruction is mixed into each program, so your RTL may contain the others too.
`--solution` applies the reference answer from tests/practice_solutions.py to a temporary copy
(used to validate the problems; do not open that file before you have tried).
"""
from pathlib import Path
import argparse
import random
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ['mips.v', 'PC.v', 'NPC.v', 'IM.v', 'GRF.v', 'EXT.v',
           'Controller.v', 'ALU.v', 'DM.v', 'Hazard.v', 'DExt.v', 'MExt.v']
M32 = 0xffffffff
BASE = 0x3000
NWORDS = 1200
STEPS = 4000
D, E, M, NONE = 0, 1, 2, 3          # Tuse values

DATA = [4, 5, 6, 7] + list(range(16, 32))
ADDR = [1, 2, 3]                    # hold small aligned addresses; written only by ori $k, $0, imm
TGT = [8, 9, 10, 11]                # jump-target registers for dbnz
CNT = [12, 13, 14]                  # small loop counters for dbnz
SPECIAL = [0xffffffff, 0x80000000, 0x7fffffff, 0x00000001, 0x00000000, 0xff00ff00, 0x00ff00ff,
           0x80808080, 0x7f7f7f7f, 0xfffffffe, 0x55555555, 0xaaaaaaaa]

# name: (format, opcode, funct)   R: op rd, rs, rt    I: op rs, rt, imm
PROBLEMS = {
    'pmaxb': ('R', 0x00, 0x2e, '卷一 第一题  字节有符号取大，目的寄存器在 E 级确定'),
    'dbnz':  ('I', 0x31, None, '卷一 第二题  减一后跳转，奇偶决定目标'),
    'amox':  ('I', 0x32, None, '卷一 第三题  读改写，相等时不写内存'),
    'rorpc': ('R', 0x00, 0x2f, '卷二 第一题  按 popcount 循环右移，目的为 rd 或 rt'),
    'bxal':  ('I', 0x33, None, '卷二 第二题  汉明距离为奇数时跳转、清槽、链接 PC+4'),
    'lbsel': ('I', 0x34, None, '卷二 第三题  按旧 rt 选字节，正负决定写 rt 还是 base'),
}
BASE_OPS = {'ori': 0x0d, 'lui': 0x0f, 'lw': 0x23, 'sw': 0x2b, 'beq': 0x04}


def s32(x):
    return x - (1 << 32) if x & 0x80000000 else x


def sx16(i):
    i &= 0xffff
    return i - 0x10000 if i & 0x8000 else i


def sx8(b):
    return b - 0x100 if b & 0x80 else b


def popcount(x):
    return bin(x & M32).count('1')


def encode(ins):
    op = ins[0]
    if op == 'nop':
        return 0
    if op in ('add', 'sub'):
        rd, rs, rt = ins[1:]
        return (rs << 21) | (rt << 16) | (rd << 11) | (0x20 if op == 'add' else 0x22)
    if op in PROBLEMS and PROBLEMS[op][0] == 'R':
        rd, rs, rt = ins[1:]
        return (PROBLEMS[op][1] << 26) | (rs << 21) | (rt << 16) | (rd << 11) | PROBLEMS[op][2]
    rs, rt, imm = ins[1:]
    opc = BASE_OPS[op] if op in BASE_OPS else PROBLEMS[op][1]
    return (opc << 26) | (rs << 21) | (rt << 16) | (imm & 0xffff)


# ---------------------------------------------------------------- program generator
def generate(seed, prob):
    r = random.Random(seed)
    prog = [('ori', 0, k, r.randrange(16) * 4) for k in ADDR]
    prog += [('ori', 0, k, r.randrange(7)) for k in CNT]
    prog += [('ori', 0, k, BASE + 4 * (NWORDS - 45)) for k in TGT]
    for k in DATA:
        prog.append(('ori', 0, k, r.randrange(1 << 16)) if r.random() < .5 else ('lui', 0, k, r.randrange(1 << 16)))
    for k, v in zip(r.sample(DATA, 6), r.sample(SPECIAL, 6)):   # boundary values
        prog += [('lui', 0, k, v >> 16), ('ori', k, k, v & 0xffff)]
    end = NWORDS - 4
    d0 = DATA + [0]
    branches = ('beq', 'dbnz', 'bxal')

    def fwd(pc, lo=1, hi=12):
        off = r.randrange(lo, hi + 1)
        return off if (pc + 4 + off * 4 - BASE) // 4 < end else 1

    def producer(reg):
        """An instruction writing reg, possibly followed by nops (tests stalls and forwarding)."""
        if reg == 0:
            return []
        if reg in ADDR:
            out = [('ori', 0, reg, r.randrange(16) * 4)]
        else:
            out = [r.choice([('add', reg, r.choice(d0), r.choice(d0)), ('lui', 0, reg, r.randrange(1 << 16)),
                             ('lw', r.choice(ADDR), reg, r.randrange(16) * 4), ('ori', r.choice(d0), reg, r.randrange(64))])]
        return out + [('nop',)] * r.choice([0, 0, 1, 2])

    def consumers(dests):
        """Instructions reading one of the possible destinations right after the new instruction."""
        out = []
        for _ in range(r.choice([1, 1, 2])):
            reg = r.choice(dests)
            kind = r.choice(['add', 'add', 'beq', 'sw', 'gap'])
            if kind == 'add':
                out.append(('add', r.choice(DATA[:4]), reg, r.choice(d0)))
            elif kind == 'gap':
                out += [('nop',), ('add', r.choice(DATA[:4]), r.choice(d0), reg)]
            elif kind == 'sw':                  # never use a base the new instruction may have overwritten
                out.append(('sw', r.choice([a for a in ADDR if a not in dests] + [0]), reg, r.randrange(16) * 4))
            else:
                out += [('beq', reg, r.choice(d0), 1), ('nop',)]   # offset 1: never skips the epilogue
        return out

    while len(prog) < end - 40:
        pc = BASE + 4 * len(prog)
        if r.random() < 0.3:
            ins_list, dests, epilogue = new_instruction(r, prob, prog, pc, fwd, d0)
            prog += ins_list
            prog += consumers(dests) if r.random() < 0.7 else []
            prog += epilogue
            continue
        op = r.choice(['add', 'sub', 'ori', 'lui', 'lw', 'sw', 'nop', 'beq', 'prod', 'special'])
        if op == 'special':
            k, v = r.choice(DATA), r.choice(SPECIAL)
            prog += [('lui', 0, k, v >> 16), ('ori', k, k, v & 0xffff)]
        elif op == 'prod':
            prog += producer(r.choice(d0))
        elif op in ('add', 'sub'):
            prog.append((op, r.choice(DATA), r.choice(d0), r.choice(d0)))
        elif op == 'ori':
            prog.append(('ori', r.choice(d0), r.choice(DATA), r.randrange(1 << 16)))
        elif op == 'lui':
            prog.append(('lui', 0, r.choice(DATA), r.randrange(1 << 16)))
        elif op == 'lw':
            prog.append(('lw', r.choice(ADDR), r.choice(DATA), r.randrange(16) * 4))
        elif op == 'sw':
            prog.append(('sw', r.choice(ADDR), r.choice(d0), r.randrange(16) * 4))
        elif op == 'beq':
            prog += [('beq', r.choice(d0), r.choice(d0), fwd(pc)), ('nop',)]
        else:
            prog.append(('nop',))
    prog += [('nop',)] * (end - len(prog))
    prog += [('beq', 0, 0, -1), ('nop',)]
    # A jump must not land on a dbnz itself: that would skip the ori that sets its target register.
    dbnz_at = {i for i, ins in enumerate(prog) if ins[0] == 'dbnz'}
    for i, ins in enumerate(prog):
        if ins[0] == 'ori' and ins[1] == 0 and ins[2] in TGT and (ins[3] - BASE) // 4 in dbnz_at:
            prog[i] = ('ori', 0, ins[2], ins[3] - 4)
        elif ins[0] in branches and i + 1 + ins[3] in dbnz_at:
            prog[i] = ins[:3] + (ins[3] - 1 if ins[3] > 1 else ins[3] + 1,)
    for i, ins in enumerate(prog[:-2]):      # no control transfer inside a delay slot
        assert not (ins[0] in branches and prog[i + 1][0] in branches), (i, ins)
    return prog


def new_instruction(r, prob, prog, pc, fwd, d0):
    """Return (instructions, registers it may write, epilogue)."""
    out = []
    srcs = []
    if prob in ('pmaxb', 'rorpc'):
        rd, rs, rt = r.choice(DATA), r.choice(d0), r.choice(d0)
        if r.random() < 0.15 and rt in DATA:
            rd = rt                                     # destination may equal a source
        if r.random() < 0.15:
            rt = rs
        srcs = [rs, rt]
        ins = (prob, rd, rs, rt)
        dests = [rd, rd ^ 1] if prob == 'pmaxb' else [rd, rt if rt else rd]
    elif prob == 'dbnz':
        rt = r.choice(TGT)
        roll = r.random()
        rs = r.choice(CNT) if roll < .6 else rt if roll < .7 else 0 if roll < .75 else r.choice(DATA)
        here = len(prog) + 1                            # index of the dbnz after the ori below
        k = r.randrange(2, 21)
        target = BASE + 4 * min(here + k, NWORDS - 45)
        out.append(('ori', 0, rt, target))
        srcs = [rs]
        ins = ('dbnz', rs, rt, fwd(BASE + 4 * here))
        dests = [rs if rs else 4]
        out += [ins, ('nop',) if r.random() < .5 else ('add', r.choice(DATA[:4]), rs, 0)]
        return [producer_simple(r, s) for s in srcs if s and s in DATA and r.random() < .3] + out, dests, []
    elif prob == 'bxal':
        rs, rt = r.choice(d0), r.choice(d0)
        if r.random() < 0.15:
            rs = 31
        srcs = [rs, rt]
        ins = ('bxal', rs, rt, fwd(pc + 8))
        out = [ins, ('add', r.choice(DATA[:4]), 31, 0) if r.random() < .5 else ('nop',)]
        pre = [producer_simple(r, s) for s in srcs if s and r.random() < .3]
        return pre + out, [31], []
    elif prob in ('amox', 'lbsel'):
        base = r.choice(ADDR + [0])
        rt = r.choice(d0)
        off = r.randrange(16) * 4 if prob == 'amox' else r.randrange(64)
        pre = []
        if prob == 'amox' and r.random() < 0.3 and rt:
            pre.append(('lw', base, rt, off))           # old word == GPR[rt]: the "equal" branch
        if prob == 'lbsel' and rt and r.random() < 0.3:
            pre.append(('ori', 0, rt, r.randrange(4)))  # small rt: pick each byte directly
        srcs = [rt]
        ins = (prob, base, rt, off)
        dests = [rt if rt else 4] if prob == 'amox' else [x for x in (rt, base) if x] or [4]
        epi = [('ori', 0, base, r.randrange(16) * 4)] if prob == 'lbsel' and base else []
        return pre + [ins], dests, epi
    pre = [producer_simple(r, s) for s in srcs if s and r.random() < .35]
    return pre + [ins], dests, []


def producer_simple(r, reg):
    if reg in ADDR:
        return ('ori', 0, reg, r.randrange(16) * 4)
    if reg in TGT or reg in CNT:
        return ('nop',)
    return r.choice([('add', reg, r.choice(DATA), 0), ('lui', 0, reg, r.randrange(1 << 16)),
                     ('lw', r.choice(ADDR), reg, r.randrange(16) * 4)])


# ---------------------------------------------------------------- reference: semantics + timing
class Entry:
    """A pipeline slot for the timing model."""
    def __init__(self, exact=0, mask=0, tnew=0, final=0):
        self.exact, self.mask, self.tnew, self.final = exact, mask, tnew, final


def need_stall(srcs, e, m):
    for reg, tuse in srcs:
        if reg == 0 or tuse == NONE:
            continue
        if e and e.exact == reg:
            if tuse < e.tnew:
                return True
            continue
        if e and (e.mask >> reg) & 1 and tuse < e.tnew:
            return True
        if m and (m.exact == reg or (m.mask >> reg) & 1) and tuse < m.tnew:
            return True
    return False


def reference(prog):
    g, mem, gw, mw = [0] * 32, {}, [], []
    e = m = None
    cycles = 4                                      # fill F/D and drain the terminal instruction to W

    def write(pc, k, v):
        if k:
            g[k] = v & M32
            gw.append((pc, k, v & M32))

    pc, npc = BASE, BASE + 4
    end_pc = BASE + 4 * (len(prog) - 2)
    for _ in range(STEPS):
        idx = (pc - BASE) // 4
        if pc & 3 or not 0 <= idx < len(prog):
            return gw, mw, None                     # jumped somewhere odd: skip this program
        ins = prog[idx]
        op = ins[0]
        nxt, clear = npc + 4, False
        srcs, entry = [], Entry()
        if op in ('add', 'sub', 'pmaxb', 'rorpc'):
            rd, rs, rt = ins[1:]
            a, b = g[rs], g[rt]
            srcs = [(rs, E), (rt, E)]
            if op in ('add', 'sub'):
                write(pc, rd, a + b if op == 'add' else a - b)
                entry = Entry(exact=rd, tnew=1)
            elif op == 'pmaxb':
                res, cnt = 0, 0
                for i in range(4):
                    x, y = sx8((a >> 8 * i) & 0xff), sx8((b >> 8 * i) & 0xff)
                    if y > x:
                        cnt += 1
                    res |= (max(x, y) & 0xff) << 8 * i
                dest = rd if cnt >= 2 else rd ^ 1
                write(pc, dest, res)
                entry = Entry(mask=((1 << rd) | (1 << (rd ^ 1))) & ~1, tnew=1, final=dest)
            else:
                k = popcount(b) % 32
                res = ((a >> k) | (a << (32 - k))) & M32
                dest = rd if res >> 31 else rt
                write(pc, dest, res)
                entry = Entry(mask=((1 << rd) | (1 << rt)) & ~1, tnew=1, final=dest)
        elif op != 'nop':
            rs, rt, imm = ins[1:]
            se = sx16(imm)
            a = (g[rs] + se) & M32
            if op == 'ori':
                srcs = [(rs, E)]
                write(pc, rt, g[rs] | (imm & 0xffff))
                entry = Entry(exact=rt, tnew=1)
            elif op == 'lui':
                write(pc, rt, (imm & 0xffff) << 16)
                entry = Entry(exact=rt, tnew=0)
            elif op == 'lw':
                srcs = [(rs, E)]
                write(pc, rt, mem.get(a, 0))
                entry = Entry(exact=rt, tnew=2)
            elif op == 'sw':
                srcs = [(rs, E), (rt, M)]
                mem[a] = g[rt]
                mw.append((pc, a, g[rt]))
            elif op == 'beq':
                srcs = [(rs, D), (rt, D)]
                if g[rs] == g[rt]:
                    nxt = (pc + 4 + se * 4) & M32
            elif op == 'dbnz':
                srcs = [(rs, D), (rt, D)]
                old_rt = g[rt]
                temp = (g[rs] - 1) & M32
                write(pc, rs, temp)
                entry = Entry(exact=rs, tnew=0)
                if temp == 0:
                    clear = True
                else:
                    nxt = old_rt if temp & 1 else (pc + 4 + se * 4) & M32
            elif op == 'bxal':
                srcs = [(rs, D), (rt, D)]
                if popcount(g[rs] ^ g[rt]) & 1:
                    write(pc, 31, pc + 4)
                    entry = Entry(exact=31, tnew=0)
                    clear = True
                    nxt = (pc + 4 + se * 4) & M32
            elif op == 'amox':
                srcs = [(rs, E), (rt, M)]
                old, v = mem.get(a, 0), g[rt]
                if old == v:
                    write(pc, rt, 0)
                else:
                    mem[a] = old ^ v
                    mw.append((pc, a, old ^ v))
                    write(pc, rt, old)
                entry = Entry(mask=(1 << rt) & ~1, tnew=2)
            elif op == 'lbsel':
                srcs = [(rs, E), (rt, M)]
                word = mem.get(a & ~3, 0)
                b = (word >> (8 * (g[rt] & 3))) & 0xff
                dest = rs if b & 0x80 else rt
                write(pc, dest, sx8(b))
                entry = Entry(mask=((1 << rs) | (1 << rt)) & ~1, tnew=2)
        # timing: stall in D until the operands can be forwarded, then issue into E
        while need_stall(srcs, e, m):
            m, e = advance(e), None
            cycles += 1
        m, e = advance(e), entry
        cycles += 1
        if clear:                                   # the cancelled delay slot is a bubble
            m, e = advance(e), None
            cycles += 1
        if pc == end_pc:
            return gw, mw, cycles
        if clear:
            pc, npc = nxt, nxt + 4
        else:
            pc, npc = npc, nxt
    return gw, mw, None


def advance(entry):
    """E -> M: one cycle older. A destination decided in E becomes exact in M."""
    if entry is None:
        return None
    tnew = max(entry.tnew - 1, 0)
    if entry.mask and entry.tnew == 1:              # DEST_E: known after E
        return Entry(exact=entry.final, tnew=0)
    return Entry(entry.exact, entry.mask, tnew)


TB = """`timescale 1ns / 1ps
module tb_practice;
    reg clk = 0, reset = 1;
    integer cycles = 0;
    mips uut(.clk(clk), .reset(reset));
    always #5 clk = ~clk;
    always @(posedge clk) if (!reset) begin
        cycles = cycles + 1;
        if (uut.W_Valid && uut.W_PC == 32'h%08x) begin $display("CYCLES %%0d", cycles); $finish; end
    end
    initial begin repeat (2) @(negedge clk); reset = 0; #%d; $display("TIMEOUT"); $finish; end
endmodule
"""


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('problem', nargs='?', choices=sorted(PROBLEMS))
    ap.add_argument('--seeds', type=int, default=150)
    ap.add_argument('--list', action='store_true')
    ap.add_argument('--solution', action='store_true', help='test the reference answer instead of your RTL')
    ap.add_argument('--keep-going', action='store_true', help='do not stop after 3 failing programs')
    args = ap.parse_args()
    if args.list or not args.problem:
        for k, v in PROBLEMS.items():
            print(f'  {k:6s} {v[3]}')
        return
    iverilog, vvp = shutil.which('iverilog'), shutil.which('vvp')
    if not iverilog or not vvp:
        raise SystemExit('iverilog/vvp not found in PATH')
    end_pc = BASE + 4 * (NWORDS - 4)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for name in SOURCES + ['Defines.vh']:
            shutil.copy2(ROOT / name, work / name)
        if args.solution:
            sys.path.insert(0, str(Path(__file__).parent))
            from practice_solutions import apply
            apply(work, args.problem)
        (work / 'tb.v').write_text(TB % (end_pc, STEPS * 4 * 10))
        res = subprocess.run([iverilog, '-g2005', '-I', str(work), '-s', 'tb_practice', '-o', 'a.out', 'tb.v'] + SOURCES,
                             cwd=work, capture_output=True, text=True)
        if res.returncode:
            raise SystemExit('compile failed:\n' + res.stdout + res.stderr)
        fails = slow = skipped = 0
        for seed in range(args.seeds):
            prog = generate(seed, args.problem)
            (work / 'code.txt').write_text(''.join('%08x\n' % encode(p) for p in prog))
            gw, mw, want_cycles = reference(prog)
            if want_cycles is None:                 # stuck in a long dbnz loop: not a useful test
                skipped += 1
                continue
            out = subprocess.run([vvp, '-n', 'a.out'], cwd=work, capture_output=True, text=True, timeout=120).stdout
            sg = [(int(a, 16), int(b), int(c, 16)) for a, b, c in
                  re.findall(r'@([0-9a-f]+): \$\s*(\d+) <= ([0-9a-f]+)', out)]
            sm = [(int(a, 16), int(b, 16), int(c, 16)) for a, b, c in
                  re.findall(r'@([0-9a-f]+): \*([0-9a-f]+) <= ([0-9a-f]+)', out)]
            got_cycles = re.search(r'CYCLES (\d+)', out)
            got_cycles = int(got_cycles.group(1)) if got_cycles else None
            bad = None
            for kind, want, got in (('GRF', gw, sg), ('DM', mw, sm)):
                j = next((j for j, w in enumerate(want) if j >= len(got) or got[j] != w), None)
                if j is None and len(got) > len(want):
                    j = len(want)
                if j is not None:
                    bad = (kind, j, want[j] if j < len(want) else None, got[j] if j < len(got) else None)
                    break
            if bad:
                fails += 1
                kind, j, w, gt = bad
                fmt = (lambda t: 'nothing' if t is None else
                       f'pc={t[0]:08x} ' + (f'${t[1]} <= {t[2]:08x}' if kind == 'GRF' else f'*{t[1]:08x} <= {t[2]:08x}'))
                print(f'seed {seed}: {kind} write #{j}: expected {fmt(w)}, got {fmt(gt)}')
                if w:
                    p = (w[0] - BASE) // 4
                    for k in range(max(0, p - 6), p + 1):
                        print(f'    {BASE + 4 * k:08x}  {prog[k]}')
            elif got_cycles is None:
                fails += 1
                print(f'seed {seed}: the terminal instruction never retired (stuck pipeline?)')
            elif got_cycles > want_cycles:
                fails += 1
                slow += 1
                print(f'seed {seed}: correct writes but {got_cycles} cycles > standard {want_cycles} '
                      f'(stalls too much: check LateMask / Tuse)')
            if fails >= 3 and not args.keep_going:
                break
        total = seed + 1 - skipped
        verdict = 'Accepted' if not fails else 'FAILED'
        print(f'{verdict}: {total - fails}/{total} random programs for {args.problem}'
              f'{" (reference answer)" if args.solution else ""}'
              f'{f", {slow} too slow" if slow else ""}')
        raise SystemExit(1 if fails else 0)


if __name__ == '__main__':
    main()
