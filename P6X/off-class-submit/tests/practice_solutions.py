"""Reference answers for P6X/模拟第二场.md -- try the problems yourself first.

apply(dest_dir, problem) edits a temporary copy of the RTL; practice.py --solution uses it.
The same code, with explanations, is in P6X/模拟第二场_参考答案.md.
"""
from pathlib import Path

DECODE_ANCHOR = "    wire IsJal = (OpCode == 6'b000011);\n"
BRANCH_ANCHOR = "    end\nendmodule"
DEXT_DECL = "    always @(*) begin\n        Jump = 1'b0;"
MEXT_DECL = "    always @(*) begin\n        WriteOK = 1'b1;"
ALU_DECL = "    always @(*) begin\n        result = 32'd0;"

SOLUTIONS = {
    'pmaxb': {
        'Defines.vh': [('`endif', "`define ALU_PMAXB 5'd11\n\n`endif")],
        'Controller.v': [
            (DECODE_ANCHOR, DECODE_ANCHOR + "    wire IsPmaxb = (OpCode == 6'b000000) && (Funct == 6'b101110);\n"),
            (BRANCH_ANCHOR, """        else if (IsPmaxb) begin // pmaxb rd, rs, rt
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_PMAXB;
            ResultSel = `RESULT_ALU;
            DestWhen = `DEST_E;
            LateMask = (32'd1 << rd) | (32'd1 << (rd ^ 5'd1));
        end
""" + BRANCH_ANCHOR)],
        'ALU.v': [
            (ALU_DECL, "    integer i;\n    reg [2:0] cnt;\n\n" + ALU_DECL + "\n        cnt = 3'd0;"),
            ("            default: begin end", """            `ALU_PMAXB: begin
                for (i = 0; i < 4; i = i + 1) begin
                    if ($signed(operand2[i*8 +: 8]) > $signed(operand1[i*8 +: 8])) begin
                        result[i*8 +: 8] = operand2[i*8 +: 8];
                        cnt = cnt + 3'd1;
                    end
                    else
                        result[i*8 +: 8] = operand1[i*8 +: 8];
                end
                SetDest = 1'b1;
                Dest = (cnt >= 3'd2) ? Instr[15:11] : (Instr[15:11] ^ 5'd1);
            end
            default: begin end""")],
    },
    'dbnz': {
        'Defines.vh': [('`endif', "`define DOP_DBNZ 3'd1\n\n`endif")],
        'Controller.v': [
            (DECODE_ANCHOR, DECODE_ANCHOR + "    wire IsDbnz = (OpCode == 6'b110001);\n"),
            (BRANCH_ANCHOR, """        else if (IsDbnz) begin // dbnz rs, rt, offset
            TuseRs = `USE_D;
            TuseRt = `USE_D;
            RegAddr = rs;
            ResultSel = `RESULT_EARLY;
            DOp = `DOP_DBNZ;
        end
""" + BRANCH_ANCHOR)],
        'DExt.v': [
            (DEXT_DECL, "    wire [31:0] DbnzTemp = Rs - 32'd1;\n\n" + DEXT_DECL),
            ("            default: ;", """            `DOP_DBNZ: begin
                SetData = 1'b1;
                Data = DbnzTemp;
                if (DbnzTemp == 32'd0)
                    ClearSlot = 1'b1;
                else begin
                    Jump = 1'b1;
                    NextPC = DbnzTemp[0] ? Rt : BranchPC;
                end
            end
            default: ;""")],
    },
    'amox': {
        'Defines.vh': [('`endif', "`define MOP_AMOX 3'd1\n\n`endif")],
        'Controller.v': [
            (DECODE_ANCHOR, DECODE_ANCHOR + "    wire IsAmox = (OpCode == 6'b110010);\n"),
            (BRANCH_ANCHOR, """        else if (IsAmox) begin // amox rt, offset(base)
            TuseRs = `USE_E;
            TuseRt = `USE_M;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemWr = 1'b1;
            RegAddr = rt;
            ResultSel = `RESULT_MEM;
            DestWhen = `DEST_M;
            LateMask = 32'd1 << rt;
            MOp = `MOP_AMOX;
        end
""" + BRANCH_ANCHOR)],
        'MExt.v': [("            default: ;", """            `MOP_AMOX: begin
                if (MemData == Rt) begin
                    StoreOK = 1'b0;
                    SetData = 1'b1;
                    Data = 32'd0;
                end
                else begin
                    SetStore = 1'b1;
                    StoreData = MemData ^ Rt;
                end
            end
            default: ;""")],
    },
    'rorpc': {
        'Defines.vh': [('`endif', "`define ALU_RORPC 5'd12\n\n`endif")],
        'Controller.v': [
            (DECODE_ANCHOR, DECODE_ANCHOR + "    wire IsRorpc = (OpCode == 6'b000000) && (Funct == 6'b101111);\n"),
            (BRANCH_ANCHOR, """        else if (IsRorpc) begin // rorpc rd, rs, rt
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUOp = `ALU_RORPC;
            ResultSel = `RESULT_ALU;
            DestWhen = `DEST_E;
            LateMask = (32'd1 << rd) | (32'd1 << rt);
        end
""" + BRANCH_ANCHOR)],
        'ALU.v': [
            (ALU_DECL, "    integer i;\n    reg [5:0] ones;\n\n" + ALU_DECL + "\n        ones = 6'd0;"),
            ("            default: begin end", """            `ALU_RORPC: begin
                for (i = 0; i < 32; i = i + 1)
                    ones = ones + operand2[i];
                // ones == 32 rotates by 0; shifting by 32 gives 0 in Verilog, so k == 0 is safe
                result = (operand1 >> ones[4:0]) | (operand1 << (6'd32 - ones[4:0]));
                SetDest = 1'b1;
                Dest = result[31] ? Instr[15:11] : Instr[20:16];
            end
            default: begin end""")],
    },
    'bxal': {
        'Defines.vh': [('`endif', "`define DOP_BXAL 3'd2\n\n`endif")],
        'Controller.v': [
            (DECODE_ANCHOR, DECODE_ANCHOR + "    wire IsBxal = (OpCode == 6'b110011);\n"),
            (BRANCH_ANCHOR, """        else if (IsBxal) begin // bxal rs, rt, offset
            TuseRs = `USE_D;
            TuseRt = `USE_D;
            RegAddr = 5'd31;
            ResultSel = `RESULT_EARLY;
            DOp = `DOP_BXAL;
        end
""" + BRANCH_ANCHOR)],
        'DExt.v': [
            (DEXT_DECL, """    wire [31:0] BxalDiff = Rs ^ Rt;
    reg [5:0] BxalOnes;
    integer bi;
    always @(*) begin
        BxalOnes = 6'd0;
        for (bi = 0; bi < 32; bi = bi + 1)
            BxalOnes = BxalOnes + BxalDiff[bi];
    end

""" + DEXT_DECL),
            ("            default: ;", """            `DOP_BXAL: begin
                if (BxalOnes[0]) begin
                    SetData = 1'b1;
                    Data = PC4;
                    ClearSlot = 1'b1;
                    Jump = 1'b1;
                    NextPC = BranchPC;
                end
                else
                    WriteOK = 1'b0;
            end
            default: ;""")],
    },
    'lbsel': {
        'Defines.vh': [('`endif', "`define MOP_LBSEL 3'd2\n\n`endif")],
        'Controller.v': [
            (DECODE_ANCHOR, DECODE_ANCHOR + "    wire IsLbsel = (OpCode == 6'b110100);\n"),
            (BRANCH_ANCHOR, """        else if (IsLbsel) begin // lbsel rt, offset(base)
            TuseRs = `USE_E;
            TuseRt = `USE_M;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            ResultSel = `RESULT_MEM;
            DestWhen = `DEST_M;
            LateMask = (32'd1 << rs) | (32'd1 << rt);
            MOp = `MOP_LBSEL;
        end
""" + BRANCH_ANCHOR)],
        'MExt.v': [
            (MEXT_DECL, "    wire [31:0] LbselShifted = MemData >> {Rt[1:0], 3'b000};\n    wire [7:0] LbselByte = LbselShifted[7:0];\n\n" + MEXT_DECL),
            ("            default: ;", """            `MOP_LBSEL: begin
                SetData = 1'b1;
                Data = {{24{LbselByte[7]}}, LbselByte};
                SetDest = 1'b1;
                Dest = LbselByte[7] ? rs : rt;
            end
            default: ;""")],
    },
}


def apply(dest, problem):
    dest = Path(dest)
    for name, edits in SOLUTIONS[problem].items():
        path = dest / name
        code = path.read_text()
        for old, new in edits:
            assert code.count(old) == 1, f'{problem}/{name}: anchor not unique: {old[:40]!r}'
            code = code.replace(old, new)
        path.write_text(code)
