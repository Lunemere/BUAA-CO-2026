#!/usr/bin/env python3
"""Recompile live RTL, compare architectural traces/state, and check stall counts.
Only the Python standard library plus iverilog/vvp are required.
All builds and generated programs live in a temporary directory.
"""
from pathlib import Path
import argparse
import itertools
import random
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ['mips.v', 'PC.v', 'NPC.v', 'IM.v', 'GRF.v', 'EXT.v',
           'Controller.v', 'ALU.v', 'DM.v', 'Hazard.v', 'DExt.v', 'MExt.v']
MASK = 0xffffffff
BASE = 0x3000


def signed(x):
    return x if x < 0x80000000 else x - 0x100000000


class Program:
    def __init__(self):
        self.items = []
        self.labels = {}

    @property
    def pc(self):
        return BASE + 4 * len(self.items)

    def emit(self, name, *args):
        self.items.append((name, args))
        return self

    def label(self, name):
        assert name not in self.labels
        self.labels[name] = self.pc
        return self

    def nops(self, count):
        for _ in range(count):
            self.emit('nop')
        return self

    def pad_to(self, addr):
        assert self.pc <= addr and addr % 4 == 0
        return self.nops((addr - self.pc) // 4)

    def finish(self):
        self.label('test_end')
        self.emit('beq', 0, 0, 'test_end').emit('nop')
        return self

    def words(self):
        result = []
        r_ops = {'add': 0x20, 'sub': 0x22, 'and': 0x24, 'or': 0x25,
                 'xor': 0x26, 'nor': 0x27, 'slt': 0x2a, 'sltu': 0x2b,
                 'movz': 0x0a, 'rol': 0x3f, 'sumrs': 0x3e, 'lwrr': 0x3d}
        i_ops = {'ori': 0x0d, 'andi': 0x0c, 'xori': 0x0e, 'addiu': 0x09,
                 'lw': 0x23, 'sw': 0x2b, 'lb': 0x20, 'lbu': 0x24,
                 'lh': 0x21, 'lhu': 0x25, 'sb': 0x28, 'sh': 0x29}
        for index, (name, args) in enumerate(self.items):
            pc = BASE + index * 4
            if name == 'nop':
                word = 0
            elif name in r_ops:
                rd, rs, rt = args
                word = rs << 21 | rt << 16 | rd << 11 | r_ops[name]
            elif name in i_ops:
                rt, rs, imm = args
                word = i_ops[name] << 26 | rs << 21 | rt << 16 | (imm & 0xffff)
            elif name == 'lui':
                rt, imm = args
                word = 0x0f << 26 | rt << 16 | imm
            elif name in ('sll', 'srl', 'sra'):
                rd, rt, shift = args
                word = rt << 16 | rd << 11 | shift << 6 | {'sll': 0, 'srl': 2, 'sra': 3}[name]
            elif name in ('beq', 'bne', 'beql', 'bposlink'):
                rs, rt, target = args
                addr = self.labels[target] if isinstance(target, str) else target
                offset = (addr - pc - 4) // 4
                assert -32768 <= offset <= 32767
                op = {'beq': 4, 'bne': 5, 'beql': 0x14, 'bposlink': 0x3e}[name]
                word = op << 26 | rs << 21 | rt << 16 | (offset & 0xffff)
            elif name in ('j', 'jal'):
                target, = args
                addr = self.labels[target] if isinstance(target, str) else target
                word = (2 if name == 'j' else 3) << 26 | ((addr >> 2) & 0x3ffffff)
            elif name == 'jr':
                word = args[0] << 21 | 8
            elif name == 'jradd':
                rs, rt = args
                word = rs << 21 | rt << 16 | 0x3c
            elif name == 'jalr':
                rd, rs = args
                word = rs << 21 | rd << 11 | 9
            else:
                raise ValueError(name)
            result.append(word)
        assert len(result) <= 4096
        return result

    def assembly(self):
        labels = {}
        for name, pc in self.labels.items():
            labels.setdefault(pc, []).append(name)
        lines = ['.text 0x3000']
        for i, (name, args) in enumerate(self.items):
            for label in labels.get(BASE + 4 * i, []):
                lines.append(label + ':')
            if name in ('lw', 'sw', 'lb', 'lbu', 'lh', 'lhu', 'sb', 'sh'):
                rt, rs, imm = args
                operands = f'${rt}, {imm}(${rs})'
            elif name in ('beq', 'bne', 'beql', 'bposlink'):
                rs, rt, target = args
                operands = f'${rs}, ${rt}, {target}'
            elif name in ('j', 'jal'):
                operands = str(args[0])
            elif name == 'lui':
                operands = f'${args[0]}, {args[1]}'
            elif name in ('ori', 'andi', 'xori', 'addiu', 'sll', 'srl', 'sra'):
                operands = f'${args[0]}, ${args[1]}, {args[2]}'
            else:
                operands = ', '.join(f'${a}' for a in args)
            lines.append('    ' + name + (' ' + operands if operands else ''))
        return '\n'.join(lines) + '\n'


def reference(words, end_pc):
    """Sequential ISA model. No RTL control fields or pipeline timing are used."""
    regs, memory = [0] * 32, [0] * 3072
    writes, stores, retired = [], [], []
    pc, next_pc = BASE, BASE + 4
    annulled_slots = 0
    in_delay = False
    for _ in range(30000):
        assert BASE <= pc < 0x7000 and pc % 4 == 0, f'invalid PC {pc:08x}'
        ins = words[(pc - BASE) // 4] if (pc - BASE) // 4 < len(words) else 0
        op, rs, rt, rd, sh, fn = ins >> 26, (ins >> 21) & 31, (ins >> 16) & 31, (ins >> 11) & 31, (ins >> 6) & 31, ins & 63
        a, b, imm = regs[rs], regs[rt], ins & 0xffff
        simm = imm if imm < 0x8000 else imm - 0x10000
        dest, value, target, control = 0, 0, next_pc + 4, False
        annul_slot = False
        if ins == 0:
            pass
        elif op == 0:
            dest = rd
            if fn == 0x20: value = a + b
            elif fn == 0x22: value = a - b
            elif fn == 0x24: value = a & b
            elif fn == 0x25: value = a | b
            elif fn == 0x26: value = a ^ b
            elif fn == 0x27: value = ~(a | b)
            elif fn == 0x2a: value = int(signed(a) < signed(b))
            elif fn == 0x2b: value = int(a < b)
            elif fn == 0: value = b << sh
            elif fn == 2: value = b >> sh
            elif fn == 3: value = signed(b) >> sh
            elif fn == 0x0a:
                value = a
                if b != 0: dest = 0
            elif fn == 0x3f:
                shift = b & 31
                value = (a << shift) | (a >> ((32 - shift) & 31))
            elif fn == 0x3e:
                dest, value = rs, a + b
            elif fn == 0x3d:
                addr = (a + b) & MASK
                assert 0 <= addr < 0x3000 and addr % 4 == 0
                value = memory[addr // 4]
            elif fn == 0x3c and rd == 0 and sh == 0:
                target, control = a + b, True
            elif fn in (8, 9):
                target, control = a, True
                dest, value = (rd if fn == 9 else 0), pc + 8
            else: raise AssertionError(f'unknown R encoding {ins:08x}')
        elif op in (9, 12, 13, 14, 15):
            dest = rt
            if op == 9: value = a + simm
            elif op == 12: value = a & imm
            elif op == 13: value = a | imm
            elif op == 14: value = a ^ imm
            else: value = imm << 16
        elif op in (0x20, 0x21, 0x23, 0x24, 0x25, 0x28, 0x29, 0x2b):
            addr = (a + simm) & MASK
            size = 4 if op in (0x23, 0x2b) else 2 if op in (0x21, 0x25, 0x29) else 1
            assert 0 <= addr < 0x3000 and addr % size == 0, f'invalid DM {addr:08x}'
            index, shift = addr // 4, (addr % 4) * 8
            mask = (1 << (size * 8)) - 1
            if op in (0x28, 0x29, 0x2b):
                memory[index] = (memory[index] & ~(mask << shift)) | ((b & mask) << shift)
                stores.append((pc, addr & ~3, memory[index]))
            else:
                dest, value = rt, (memory[index] >> shift) & mask
                if op in (0x20, 0x21) and value & (1 << (size * 8 - 1)):
                    value -= 1 << (size * 8)
        elif op in (4, 5, 0x14, 0x3e):
            control = True
            take = (a == b) if op in (4, 0x14) else (a != b) if op == 5 else signed(a) > 0
            target = pc + 4 + 4 * simm if take else pc + 8
            annul_slot = op == 0x14 and not take
            if op == 0x3e and take:
                dest, value = 31, pc + 8
        elif op in (2, 3):
            target, control = ((pc + 4) & 0xf0000000) | ((ins & 0x3ffffff) << 2), True
            if op == 3: dest, value = 31, pc + 8
        else:
            raise AssertionError(f'unknown instruction {ins:08x}')
        assert not (in_delay and control), f'control in delay slot {pc:08x}'
        if dest != 0:
            regs[dest] = value & MASK
            writes.append((pc, dest, regs[dest]))
        retired.append((pc, ins))
        if pc == end_pc:
            return writes, stores, retired, regs, memory, annulled_slots
        if annul_slot:
            annulled_slots += 1
            pc, next_pc, in_delay = target & MASK, (target + 4) & MASK, False
        else:
            pc, next_pc, in_delay = next_pc, target & MASK, control
    raise AssertionError('reference did not terminate')


def pair_cases():
    producers = ['add', 'sub', 'ori', 'lui', 'lw', 'and', 'jal']
    consumers = ['add_rs', 'add_rt', 'sub_rs', 'sub_rt', 'ori', 'lw_base',
                 'sw_base', 'sw_data', 'beq_rs', 'beq_rt', 'jr']
    for prod, cons, gap in itertools.product(producers, consumers, range(4)):
        if prod in ('lui', 'jal') and cons in ('lw_base', 'sw_base', 'jr'):
            continue
        if prod == 'jal' and gap == 0 and cons.startswith('beq'):
            continue
        p = Program()
        value = 0x3100 if cons == 'jr' else 64
        p.emit('ori', 20, 0, value).emit('ori', 21, 0, 1).emit('ori', 22, 0, value + 1)
        p.emit('sw', 20, 0, 0).emit('ori', 23, 0, 0x5aa5).emit('sw', 23, 0, 64).nops(4)
        dest = 31 if prod == 'jal' else 1
        if prod == 'add': p.emit('add', dest, 20, 0)
        elif prod == 'sub': p.emit('sub', dest, 22, 21)
        elif prod == 'ori': p.emit('ori', dest, 0, value)
        elif prod == 'lui': p.emit('lui', dest, 0x1234)
        elif prod == 'lw': p.emit('lw', dest, 0, 0)
        elif prod == 'and': p.emit('and', dest, 20, 20)
        else: p.emit('jal', p.pc + 8)
        p.nops(gap)
        use = 1
        if cons.endswith('_rs') and cons.startswith(('add', 'sub')):
            p.emit(cons[:3], 2, dest, 21)
        elif cons.endswith('_rt') and cons.startswith(('add', 'sub')):
            p.emit(cons[:3], 2, 21, dest)
        elif cons == 'ori': p.emit('ori', 2, dest, 0x8000)
        elif cons == 'lw_base': p.emit('lw', 2, dest, 0)
        elif cons == 'sw_base': p.emit('sw', 23, dest, 4)
        elif cons == 'sw_data':
            p.emit('sw', dest, 0, 128)
            use = 2
        elif cons.startswith('beq'):
            p.emit('beq', dest if cons == 'beq_rs' else 20,
                   20 if cons == 'beq_rs' else dest, 'target')
            p.emit('ori', 3, 0, 0x1111).emit('ori', 4, 0, 0x2222).label('target')
            use = 0
        elif cons == 'jr':
            p.emit('jr', dest).emit('ori', 3, 0, 0x1111).emit('ori', 4, 0, 0x2222)
            p.pad_to(0x3100)
            use = 0
        p.emit('ori', 5, 0, 0x3333).finish()
        latency = 0 if prod in ('lui', 'jal') else 2 if prod == 'lw' else 1
        yield f'pair_{prod}_{cons}_{gap}', p, max(0, latency - gap - use), 0


def directed_cases():
    # Latest writer wins, including an early result shadowing an unfinished load.
    p = Program().emit('ori', 2, 0, 9).emit('sw', 2, 0, 0)
    p.emit('lw', 1, 0, 0).emit('lui', 1, 0x1234).emit('beq', 1, 0, 'bad')
    p.emit('add', 3, 1, 1).emit('ori', 1, 0, 5).emit('ori', 1, 0, 6)
    p.emit('lw', 1, 0, 0).emit('add', 4, 1, 1).emit('sw', 4, 0, 4)
    p.label('bad').finish()
    yield 'priority', p, 1, 0
    # Writes to zero and unused rt fields must not stall.
    p = Program().emit('ori', 1, 0, 8).emit('sw', 1, 0, 0)
    p.emit('lw', 0, 0, 0).emit('beq', 0, 0, 'target').emit('add', 2, 0, 0)
    p.label('target').emit('lw', 1, 0, 0).emit('ori', 1, 0, 7)
    p.emit('lw', 1, 0, 0).emit('lui', 1, 0x8000).emit('sub', 3, 0, 1).finish()
    yield 'zero_unused', p, 0, 0
    # Both signed immediate addressing and the last DM word.
    p = Program().emit('ori', 1, 0, 0x2ffc).emit('lui', 2, 0x8000).emit('ori', 2, 2, 0xffff)
    p.emit('sw', 2, 1, 0).emit('lw', 3, 1, 0).emit('sw', 3, 1, -4)
    p.emit('lw', 4, 1, -4).emit('add', 5, 4, 2).emit('sub', 6, 0, 2).finish()
    yield 'memory_boundary_overflow', p, 1, 0
    # Backward branch; delay-slot stores; a taken branch following a stalled compare.
    p = Program().emit('ori', 1, 0, 3).emit('ori', 2, 0, 1).label('loop')
    p.emit('sub', 1, 1, 2).emit('beq', 1, 0, 'done').emit('sw', 1, 0, 0)
    p.emit('beq', 0, 0, 'loop').emit('ori', 3, 3, 4)
    p.label('done').emit('lw', 4, 0, 0).finish()
    yield 'backward_delay', p, 3, 0
    # A return address overwritten in the jal delay slot is newer than jal's link.
    p = Program().emit('jal', 'function').emit('add', 7, 31, 0)
    p.label('return').emit('beq', 0, 0, 'done').emit('ori', 8, 0, 5)
    p.label('function').emit('jr', 31).emit('add', 9, 7, 31)
    p.label('done').finish()
    yield 'call_return', p, 0, 0
    # A delayed load consumer must execute exactly once across a stall.
    p = Program().emit('ori', 1, 0, 0x1234).emit('sw', 1, 0, 0)
    p.emit('lw', 2, 0, 0).emit('beq', 2, 1, 'done').emit('sw', 2, 0, 4)
    p.emit('ori', 3, 0, 0xffff).label('done').finish()
    yield 'stall_delay_slot', p, 2, 0
    yield 'reset_during_stall', p, 2, 1
    p = Program().emit('ori', 1, 0, 1).emit('ori', 2, 0, 2).emit('sw', 2, 0, 0).finish()
    yield 'reset_during_writes', p, 0, 2
    # Last legal instruction word and PC truncation errors.
    p = Program().emit('jal', 0x6ff0).emit('add', 1, 31, 0).pad_to(0x6ff0)
    p.emit('ori', 2, 0, 7).emit('sw', 2, 0, 0).finish()
    yield 'im_boundary', p, 0, 0


def random_case(seed, extended=False):
    rng = random.Random(seed)
    p = Program()
    for r in range(1, 16): p.emit('ori', r, 0, rng.randrange(0x10000))
    for i in range(350):
        rd, rs, rt = (rng.randrange(0, 16) for _ in range(3))
        choices = ['add', 'sub', 'ori', 'lui', 'lw', 'sw', 'beq', 'jal', 'jr', 'nop', 'and']
        if extended: choices += ['xor', 'nor', 'slt', 'sltu', 'sll', 'sra', 'andi', 'addiu', 'movz', 'rol', 'lb', 'lhu', 'sb', 'sh', 'sumrs', 'bne']
        kind = rng.choice(choices)
        if kind in ('add', 'sub', 'and', 'xor', 'nor', 'slt', 'sltu', 'movz', 'rol', 'sumrs'):
            p.emit(kind, rd, rs, rt)
        elif kind in ('ori', 'andi', 'addiu'): p.emit(kind, rd, rs, rng.randrange(0x10000))
        elif kind == 'lui': p.emit(kind, rd, rng.randrange(0x10000))
        elif kind in ('sll', 'sra'): p.emit(kind, rd, rt, rng.randrange(32))
        elif kind in ('lw', 'sw', 'lb', 'lhu', 'sb', 'sh'):
            align = 4 if kind in ('lw', 'sw') else 2 if kind in ('lhu', 'sh') else 1
            p.emit(kind, rt, 0, align * rng.randrange(32))
        elif kind in ('beq', 'bne'):
            p.emit(kind, rs, rt if rng.random() < .5 else rs, f't{i}')
            p.emit('sw', rs, 0, 128).emit('ori', rd, rs, 0x4321).label(f't{i}')
        elif kind == 'jal':
            p.emit('jal', f't{i}').emit('add', rd, 31, rs)
            p.emit('ori', rt, 0, 0xeeee).label(f't{i}')
        elif kind == 'jr':
            p.emit('ori', 25, 0, p.pc + 16).emit('jr', 25)
            p.emit('sw', rs, 0, 132).emit('ori', rt, 0, 0xeeee)
        else: p.emit('nop')
    return p.finish()


def extension_sources(destination):
    """Apply the documented exam edits to a temporary copy, never the working CPU."""
    for name in SOURCES + ['Defines.vh']:
        shutil.copy2(ROOT / name, destination / name)
    path = destination / 'Controller.v'
    code = path.read_text()
    declarations = """
    wire IsOr = (OpCode == 6'b000000) && (Funct == 6'b100101);
    wire IsXor = (OpCode == 6'b000000) && (Funct == 6'b100110);
    wire IsNor = (OpCode == 6'b000000) && (Funct == 6'b100111);
    wire IsSlt = (OpCode == 6'b000000) && (Funct == 6'b101010);
    wire IsSltu = (OpCode == 6'b000000) && (Funct == 6'b101011);
    wire IsMovz = (OpCode == 6'b000000) && (Funct == 6'b001010);
    wire IsRol = (OpCode == 6'b000000) && (Funct == 6'b111111);
    wire IsSumrs = (OpCode == 6'b000000) && (Funct == 6'b111110);
    wire IsSll = (OpCode == 6'b000000) && (Funct == 6'b000000);
    wire IsSrl = (OpCode == 6'b000000) && (Funct == 6'b000010);
    wire IsSra = (OpCode == 6'b000000) && (Funct == 6'b000011);
    wire IsJalr = (OpCode == 6'b000000) && (Funct == 6'b001001);
    wire IsLwrr = (OpCode == 6'b000000) && (Funct == 6'b111101);
    wire IsJradd = (OpCode == 6'b000000) && (Funct == 6'b111100) && (Instr[15:6] == 10'd0);
    wire IsAndi = (OpCode == 6'b001100);
    wire IsXori = (OpCode == 6'b001110);
    wire IsAddiu = (OpCode == 6'b001001);
    wire IsLb = (OpCode == 6'b100000);
    wire IsLbu = (OpCode == 6'b100100);
    wire IsLh = (OpCode == 6'b100001);
    wire IsLhu = (OpCode == 6'b100101);
    wire IsSb = (OpCode == 6'b101000);
    wire IsSh = (OpCode == 6'b101001);
    wire IsBeql = (OpCode == 6'b010100);
    wire IsBne = (OpCode == 6'b000101);
    wire IsBposlink = (OpCode == 6'b111110);
"""
    branches = """
        else if (IsOr) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_OR;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsXor) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_XOR;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsNor) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_NOR;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsSlt) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_SLT;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsSltu) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_SLTU;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsMovz) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_MOVZ;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsRol) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_ROL;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsSumrs) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_ADD;
            RegAddr = rs;
            ResultSel = `RESULT_ALU;
        end
        else if (IsSll) begin
            TuseRt = `USE_E;
            ASel = `A_SHAMT;
            ALUOp = `ALU_SLL;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsSrl) begin
            TuseRt = `USE_E;
            ASel = `A_SHAMT;
            ALUOp = `ALU_SRL;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsSra) begin
            TuseRt = `USE_E;
            ASel = `A_SHAMT;
            ALUOp = `ALU_SRA;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsJalr) begin
            TuseRs = `USE_D;
            NPC_Sel = `NPC_REG;
            RegAddr = rd;
            ResultSel = `RESULT_EARLY;
            EarlyData = PC + 32'd8;
        end
        else if (IsLwrr) begin
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b0;
            MemSize = `MEM_WORD;
            RegAddr = rd;
            ResultSel = `RESULT_MEM;
        end
        else if (IsJradd) begin
            TuseRs = `USE_D;
            TuseRt = `USE_D;
            NPC_Sel = `NPC_RS_RT;
        end
        else if (IsAndi) begin
            TuseRs = `USE_E;
            ALUOp = `ALU_AND;
            ALUSrc = 1'b1;
            EXTOp = 1'b0;
            RegAddr = rt;
            ResultSel = `RESULT_ALU;
        end
        else if (IsXori) begin
            TuseRs = `USE_E;
            ALUOp = `ALU_XOR;
            ALUSrc = 1'b1;
            EXTOp = 1'b0;
            RegAddr = rt;
            ResultSel = `RESULT_ALU;
        end
        else if (IsAddiu) begin
            TuseRs = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            RegAddr = rt;
            ResultSel = `RESULT_ALU;
        end
        else if (IsLb) begin
            TuseRs = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemSize = `MEM_BYTE;
            LoadUnsigned = 1'b0;
            RegAddr = rt;
            ResultSel = `RESULT_MEM;
        end
        else if (IsLbu) begin
            TuseRs = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemSize = `MEM_BYTE;
            LoadUnsigned = 1'b1;
            RegAddr = rt;
            ResultSel = `RESULT_MEM;
        end
        else if (IsLh) begin
            TuseRs = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemSize = `MEM_HALF;
            LoadUnsigned = 1'b0;
            RegAddr = rt;
            ResultSel = `RESULT_MEM;
        end
        else if (IsLhu) begin
            TuseRs = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemSize = `MEM_HALF;
            LoadUnsigned = 1'b1;
            RegAddr = rt;
            ResultSel = `RESULT_MEM;
        end
        else if (IsSb) begin
            TuseRs = `USE_E;
            TuseRt = `USE_M;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemSize = `MEM_BYTE;
            MemWr = 1'b1;
        end
        else if (IsSh) begin
            TuseRs = `USE_E;
            TuseRt = `USE_M;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemSize = `MEM_HALF;
            MemWr = 1'b1;
        end
        else if (IsBeql) begin
            TuseRs = `USE_D;
            TuseRt = `USE_D;
            CmpOp = `CMP_EQ;
            NPC_Sel = `NPC_BRANCH;
            SlotMode = `SLOT_CLEAR_IF_FALSE;
        end
        else if (IsBne) begin
            TuseRs = `USE_D;
            TuseRt = `USE_D;
            CmpOp = `CMP_NE;
            NPC_Sel = `NPC_BRANCH;
        end
        else if (IsBposlink) begin
            TuseRs = `USE_D;
            CmpOp = `CMP_GTZ;
            NPC_Sel = `NPC_BRANCH;
            RegAddr = 5'd31;
            ResultSel = `RESULT_EARLY;
            EarlyData = PC + 32'd8;
            LinkOnlyTaken = 1'b1;
        end
"""
    start = '    always @(*) begin'
    end = '    end\nendmodule'
    if code.count(start) != 1 or code.count(end) != 1:
        raise ValueError('Cannot locate the combinational decoder in Controller.v')
    code = code.replace(start, declarations + '\n' + start)
    path.write_text(code.replace(end, branches + end))
    path = destination / 'Defines.vh'
    path.write_text(path.read_text().replace('`endif', """`define ALU_ROL   5'd16
`define ALU_MOVZ  5'd12
`define NPC_RS_RT 3'd4
`endif"""))
    path = destination / 'NPC.v'
    path.write_text(path.read_text().replace('case (NPC_Sel)', '''case (NPC_Sel)
            `NPC_RS_RT: NextPC = Rs + Rt;'''))
    path = destination / 'ALU.v'
    path.write_text(path.read_text().replace('            default: begin end', '''            `ALU_ROL: result = (operand1 << operand2[4:0]) |
                               (operand1 >> ((32 - operand2[4:0]) & 31));
            `ALU_MOVZ: begin result = operand1; WriteOK = (operand2 == 0); end
            default: begin end'''))


def extension_cases():
    # The loaded value reverses the comparison after two stalls.
    # Check both outcomes, with a store or a register write in the slot.
    for loaded, slot in itertools.product((0, 1), ('sw', 'ori')):
        initial = 1 - loaded
        p = Program().emit('ori', 1, 0, initial).emit('ori', 2, 0, loaded)
        p.emit('sw', 2, 0, 0).emit('lw', 1, 0, 0).emit('beql', 1, 0, 'target')
        if slot == 'sw':
            p.emit('sw', 2, 0, 4)
        else:
            p.emit('ori', 3, 0, 7)
        p.emit('ori', 4, 0, 9).label('target').emit('add', 5, 3, 4).finish()
        yield f'extension_beql_{loaded}_{slot}', p, 2, 0
    p = Program().emit('ori', 1, 0, 0x3000).emit('ori', 2, 0, 0x20)
    p.emit('jradd', 1, 2).emit('sw', 2, 0, 0)  # Delay slot must execute.
    p.emit('sw', 1, 0, 4).pad_to(0x3020).emit('lw', 3, 0, 0).finish()
    yield 'extension_npc_high_bit', p, 1, 0
    p = Program().emit('lui', 1, 0x89ab).emit('ori', 1, 1, 0xcdef).emit('sw', 1, 0, 0)
    for offset in range(4):
        p.emit('lb', 2, 0, offset).emit('add', 3, 2, 2).emit('lbu', 4, 0, offset)
    for offset in (0, 2):
        p.emit('lh', 5, 0, offset).emit('lhu', 6, 0, offset)
    for offset in range(4):
        p.emit('sb', 1, 0, offset + 4).emit('lw', 7, 0, 4)
    for offset in (0, 2):
        p.emit('sh', 1, 0, offset + 8).emit('lw', 8, 0, 8)
    p.emit('lh', 9, 0, 0).emit('sh', 9, 0, 10).emit('lw', 10, 0, 8).finish()
    yield 'extension_memory', p, None, 0
    p = Program().emit('lui', 1, 0x8000).emit('ori', 1, 1, 0x1234)
    for shift in (0, 1, 16, 31):
        for op in ('sll', 'srl', 'sra'): p.emit(op, 2, 1, shift).emit('add', 3, 2, 1)
        p.emit('ori', 4, 0, shift).emit('rol', 5, 1, 4).emit('sw', 5, 0, shift * 4)
    p.emit('slt', 6, 1, 0).emit('sltu', 7, 1, 0).emit('xori', 8, 1, 0xffff)
    p.emit('andi', 9, 8, 0xaaaa).emit('nor', 10, 9, 6).emit('or', 11, 9, 6)
    p.emit('addiu', 12, 0, -1).emit('sumrs', 0, 12, 6).emit('add', 13, 12, 1).finish()
    yield 'extension_calculation', p, None, 0
    # Failed conditional writer must expose the previous writer to its consumers.
    p = Program().emit('ori', 1, 0, 11).emit('ori', 2, 0, 22).emit('sw', 1, 0, 0)
    p.emit('lw', 3, 0, 0).emit('movz', 3, 2, 1).emit('add', 4, 3, 3)
    p.emit('movz', 3, 2, 0).emit('beq', 3, 2, 'taken').emit('sw', 3, 0, 4)
    p.emit('ori', 5, 0, 0xffff).label('taken')
    p.emit('movz', 3, 1, 2).emit('beq', 3, 2, 'done').emit('add', 6, 3, 3)
    p.emit('ori', 7, 0, 0xffff).label('done').finish()
    yield 'extension_conditional_write', p, 2, 0
    p = Program().emit('ori', 1, 0, 0).emit('bposlink', 1, 0, 'skip')
    p.emit('add', 2, 31, 0).emit('ori', 1, 0, 1).emit('bposlink', 1, 0, 'skip')
    p.emit('add', 3, 31, 0).emit('ori', 4, 0, 0xffff).label('skip')
    p.emit('bne', 2, 3, 'done').emit('add', 5, 31, 0).emit('ori', 6, 0, 0xffff)
    p.label('done').finish()
    yield 'extension_conditional_link', p, 3, 0
    p = Program().emit('ori', 1, 0, 0x3020).emit('jalr', 7, 1).emit('add', 8, 7, 0)
    p.emit('beq', 0, 0, 'done').emit('ori', 9, 0, 9).pad_to(0x3020)
    p.emit('jr', 7).emit('add', 10, 8, 7).label('done').finish()
    yield 'extension_jalr', p, 1, 0
    p = Program().emit('ori', 20, 0, 64).emit('ori', 21, 0, 4).emit('ori', 3, 0, 0xcccc)
    p.emit('sw', 3, 0, 68).emit('sw', 21, 0, 0).emit('lw', 21, 0, 0)
    p.emit('lwrr', 4, 20, 21).emit('beq', 4, 3, 'done').emit('sw', 4, 0, 72)
    p.emit('ori', 5, 0, 0xffff).label('done').emit('add', 6, 4, 4).finish()
    yield 'extension_indexed_load', p, 3, 0


def build(source, out):
    command = ['iverilog', '-g2005', '-Wall', '-I', str(source), '-s', 'tb_regression',
               '-o', str(out)] + [str(source / n) for n in SOURCES] + [str(ROOT / 'tests/tb_regression.v')]
    # Icarus searches its working directory for Defines.vh before -I.
    result = subprocess.run(command, cwd=source, text=True, capture_output=True, timeout=30)
    if result.returncode or result.stderr:
        raise RuntimeError(result.stdout + result.stderr)


def unit_tests(work):
    for unit in ('alu', 'controller', 'npc', 'pc', 'grf', 'dm'):
        binary = work / (unit + '.vvp')
        command = ['iverilog', '-g2005', '-Wall', '-I', str(ROOT),
                   '-s', 'testbench_' + unit, '-o', str(binary)]
        command += [str(p) for p in sorted(ROOT.glob('*.v'))]
        result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True, timeout=30)
        if result.returncode or result.stderr:
            raise RuntimeError(result.stdout + result.stderr)
        result = subprocess.run(['vvp', str(binary)], text=True, capture_output=True, timeout=10)
        assert result.returncode == 0 and 'PASS' in result.stdout and 'FAIL' not in result.stdout, result.stdout + result.stderr
    print('Units: 6 testbenches passed')


def trace_text(entry, memory=False):
    if entry is None: return 'none'
    pc, destination, value = entry
    return f'@{pc:08x}: *{destination:08x} <= {value:08x}' if memory else f'@{pc:08x}: ${destination} <= {value:08x}'


def write_code(path, words):
    if len(words) > 4096:
        raise ValueError('program does not fit in IM')
    padded = list(words) + [0] * (4096 - len(words))
    path.write_text(''.join(f'{word:08x}\n' for word in padded))


def run_case(binary, work, name, program, expected_stalls, reset_kind):
    words, end_pc = program.words(), program.labels['test_end']
    expected = reference(words, end_pc)
    write_code(work / 'code.txt', words)
    result = subprocess.run(['vvp', str(binary), f'+end_pc={end_pc:08x}', f'+reset_kind={reset_kind}'],
                            cwd=work, text=True, capture_output=True, timeout=15)
    raw = result.stdout
    if result.returncode or 'FAIL' in raw or 'DONE' not in raw:
        raise AssertionError(name + '\n' + raw[-4000:] + result.stderr)
    # EPOCH is emitted only when restarting after synchronous reset.
    output = raw.rsplit('EPOCH\n', 1)[-1]
    writes, stores, retired, regs, memory = [], [], [], [None] * 32, [0] * 3072
    stalls = output.count('STALL ')
    cycles = None
    for line in output.splitlines():
        match = re.fullmatch(r'\s*\d+@([0-9a-f]{8}): ([*$])\s*([0-9a-f]+) <= ([0-9a-f]{8})', line)
        if match:
            pc, kind, dest, value = match.groups()
            entry = int(pc, 16), int(dest, 16 if kind == '*' else 10), int(value, 16)
            (stores if kind == '*' else writes).append(entry)
        elif line.startswith('RETIRE '): retired.append(tuple(int(x, 16) for x in line.split()[1:]))
        elif line.startswith('REG '):
            _, index, value = line.split(); regs[int(index)] = int(value, 16)
        elif line.startswith('MEM '):
            _, index, value = line.split(); memory[int(index)] = int(value, 16)
        elif line.startswith('DONE '): cycles = int(line.split()[1])
        elif '@' in line: raise AssertionError('unparsed/unknown write: ' + line)
    for actual, wanted, is_memory in ((writes, expected[0], False), (stores, expected[1], True)):
        if actual != wanted:
            for a, b in itertools.zip_longest(actual, wanted):
                if a != b:
                    (work / 'failed.asm').write_text(program.assembly())
                    raise AssertionError(f'{name}: Wrong answer; We got "{trace_text(a, is_memory)}" when we expected "{trace_text(b, is_memory)}"')
    assert retired == expected[2], f'{name}: retired instruction/PC sequence differs'
    assert regs == expected[3], f'{name}: final GRF differs'
    assert memory == expected[4], f'{name}: final DM differs'
    if expected_stalls is not None:
        assert stalls == expected_stalls, f'{name}: stalls {stalls}, expected {expected_stalls}'
    assert cycles == len(retired) + 4 + stalls + expected[5], f'{name}: unexpected pipeline bubbles'
    return len(retired), len(writes) + len(stores), stalls


def smoke():
    p = Program().emit('ori', 1, 0, 7).emit('lui', 2, 0x1234).emit('ori', 2, 2, 0x5678)
    p.emit('add', 3, 1, 2).emit('sw', 3, 0, 0).emit('lw', 4, 0, 0)
    p.emit('sub', 5, 4, 2).emit('beq', 5, 1, 'call').emit('sw', 5, 0, 4)
    p.emit('ori', 6, 0, 0xffff).label('call').emit('jal', 'function').emit('add', 7, 31, 0)
    p.emit('beq', 0, 0, 'done').emit('nop').label('function')
    p.emit('jr', 31).emit('add', 8, 7, 1).label('done').finish()
    return p


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--seeds', type=int, default=12)
    parser.add_argument('--no-extensions', action='store_true')
    parser.add_argument('--write-smoke', action='store_true', help='write the provided demo to test.asm and code.txt')
    args = parser.parse_args()
    if args.write_smoke:
        p = smoke()
        (ROOT / 'test.asm').write_text(p.assembly())
        write_code(ROOT / 'code.txt', p.words())
    for tool in ('iverilog', 'vvp'):
        if not shutil.which(tool): raise SystemExit(f'Missing {tool}')
    total = [0, 0, 0]
    count = 0
    with tempfile.TemporaryDirectory(prefix='p6x-regression-') as temp:
        work = Path(temp)
        unit_tests(work)
        binary = work / 'base.vvp'
        build(ROOT, binary)
        cases = list(pair_cases()) + list(directed_cases()) + [('smoke', smoke(), 2, 0)]
        cases += [(f'random_{s}', random_case(s), None, 0) for s in range(args.seeds)]
        for case in cases:
            result = run_case(binary, work, *case)
            total = [a + b for a, b in zip(total, result)]
            count += 1
        print(f'Base: {count} programs passed')
        if not args.no_extensions:
            source = work / 'extension'; source.mkdir()
            extension_sources(source)
            binary = work / 'extended.vvp'
            build(source, binary)
            cases = list(extension_cases())
            cases += [(f'extended_random_{s}', random_case(1000 + s, True), None, 0) for s in range(args.seeds)]
            for case in cases:
                result = run_case(binary, work, *case)
                total = [a + b for a, b in zip(total, result)]
                count += 1
            print(f'Extension rehearsal: {len(cases)} programs passed (temporary RTL only)')
    print(f'Accepted: {count} programs, {total[0]} retired instructions, {total[1]} writes, {total[2]} stalls')


if __name__ == '__main__':
    main()
