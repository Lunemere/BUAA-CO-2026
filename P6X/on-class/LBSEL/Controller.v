`timescale 1ns / 1ps
`include "Defines.vh"

module Controller(
    input [31:0] Instr,
    input [31:0] PC,
    output reg [4:0] A1,
    output reg [4:0] A2,
    output reg [4:0] RegAddr,
    output reg [1:0] TuseRs,
    output reg [1:0] TuseRt,
    output [1:0] Tnew,  // indicate how much time remains before it can be forwarded
    output reg [4:0] ALUOp,
    output reg [2:0] ASel,
    output reg ALUSrc,
    output reg EXTOp,
    output reg [2:0] ResultSel,
    output reg [31:0] EarlyData,
    output reg MemWr,
    output reg [2:0] MemSize,
    output reg LoadUnsigned,
    output reg [2:0] NPC_Sel,
    output reg [3:0] CmpOp,
    output reg LinkOnlyTaken,
    output reg [2:0] SlotMode,
    // Exam hooks (see the add-instruction manual, section 10)
    output reg [2:0] DOp,       // custom D-stage logic in DExt.v
    output reg [2:0] MOp,       // custom M-stage logic in MExt.v
    output reg [1:0] DestWhen,  // DEST_FIXED / DEST_E / DEST_M
    output reg [31:0] LateMask  // bit i = 1: register i may be written (only while DestWhen != FIXED)
);
    wire [5:0] OpCode = Instr[31:26];
    wire [5:0] Funct = Instr[5:0];
    wire [4:0] rs = Instr[25:21];
    wire [4:0] rt = Instr[20:16];
    wire [4:0] rd = Instr[15:11];

    // Instruction encoding. R-type checks both the upper 6-bit OpCode and the lower 6-bit Funct.
    wire IsAdd = (OpCode == 6'b000000) && (Funct == 6'b100000);
    wire IsSub = (OpCode == 6'b000000) && (Funct == 6'b100010);
    wire IsAnd = (OpCode == 6'b000000) && (Funct == 6'b100100);
    wire IsJr  = (OpCode == 6'b000000) && (Funct == 6'b001000);

    // The following instructions only look at OpCode; the lower 6 bits are an immediate or a jump target.
    wire IsOri = (OpCode == 6'b001101);
    wire IsLui = (OpCode == 6'b001111);
    wire IsLw  = (OpCode == 6'b100011);
    wire IsSw  = (OpCode == 6'b101011);
    wire IsBeq = (OpCode == 6'b000100);
    wire IsJ   = (OpCode == 6'b000010);
    wire IsJal = (OpCode == 6'b000011);
    wire IsLBSEL = (OpCode == 6'b110100);

    // Tnew is counted from the E stage. ALU results can be forwarded in the M stage; memory results in the W stage.
    // A destination decided in E/M also delays forwarding until that decision is latched.
    // Instructions that write nothing have RegAddr=0, which Hazard ignores whatever Tnew is.
    assign Tnew = (ResultSel == `RESULT_MEM || DestWhen == `DEST_M) ? 2'd2 :
                  (ResultSel == `RESULT_ALU || DestWhen == `DEST_E) ? 2'd1 : 2'd0;

    always @(*) begin
        // nop and unrecognized encodings use these defaults. RegAddr=0 means no register write.
        A1 = rs;
        A2 = rt;
        RegAddr = 5'd0;
        TuseRs = `USE_NONE; // indicate when to use Rs
        TuseRt = `USE_NONE;
        ALUOp = `ALU_ADD;
        ASel = `A_RS;    // the first ALU input is rs
        ALUSrc = 1'b0;   // the second ALU input is rt
        EXTOp = 1'b0;    // determines whether to sign-extend
        ResultSel = `RESULT_ALU;
        EarlyData = PC + 32'd8;
        MemWr = 1'b0;
        MemSize = `MEM_WORD;
        LoadUnsigned = 1'b0;
        NPC_Sel = `NPC_SEQ;
        CmpOp = `CMP_EQ;
        LinkOnlyTaken = 1'b0;
        SlotMode = `SLOT_KEEP;
        DOp = `DOP_NONE;
        MOp = `MOP_NONE;
        DestWhen = `DEST_FIXED;
        LateMask = 32'hffff_fffe;  // every register: always correct, but slow -> list the exact set

        if (IsAdd) begin // add rd, rs, rt
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUSrc = 1'b0;
            ALUOp = `ALU_ADD;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsSub) begin // sub rd, rs, rt
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUSrc = 1'b0;
            ALUOp = `ALU_SUB;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsAnd) begin // and rd, rs, rt
            TuseRs = `USE_E;
            TuseRt = `USE_E;
            ALUSrc = 1'b0;
            ALUOp = `ALU_AND;
            RegAddr = rd;
            ResultSel = `RESULT_ALU;
        end
        else if (IsOri) begin // ori rt, rs, imm16
            TuseRs = `USE_E;
            ALUOp = `ALU_OR;
            ALUSrc = 1'b1; // the second operand is the immediate
            EXTOp = 1'b0;  // zero extension
            RegAddr = rt;
            ResultSel = `RESULT_ALU;
        end
        else if (IsLui) begin // lui rt, imm16
            RegAddr = rt;
            ResultSel = `RESULT_EARLY;
            EarlyData = {Instr[15:0], 16'b0};
        end
        else if (IsLw) begin // lw rt, offset(rs)
            TuseRs = `USE_E;
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1; // address = rs + sign-extended offset
            MemSize = `MEM_WORD;
            RegAddr = rt;
            ResultSel = `RESULT_MEM;
        end
        else if (IsSw) begin // sw rt, offset(rs)
            TuseRs = `USE_E; // rs is used in the E stage to compute the address
            TuseRt = `USE_M; // rt is used in the M stage to write memory
            ALUOp = `ALU_ADD;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            MemSize = `MEM_WORD;
            MemWr = 1'b1;
        end
        else if (IsBeq) begin // beq rs, rt, offset
            TuseRs = `USE_D;
            TuseRt = `USE_D;
            CmpOp = `CMP_EQ;
            NPC_Sel = `NPC_BRANCH;
        end
        else if (IsJr) begin // jr rs
            TuseRs = `USE_D;
            NPC_Sel = `NPC_REG;
        end
        else if (IsJ) begin // j target
            NPC_Sel = `NPC_IMM;
        end
        else if (IsJal) begin // jal target
            NPC_Sel = `NPC_IMM;
            RegAddr = 5'd31;
            ResultSel = `RESULT_EARLY;
            EarlyData = PC + 32'd8;
        end
        else if (IsLBSEL) begin // lbsel rt, offset(base)
            TuseRs = `USE_E;
            TuseRt = `USE_M;
            ALUSrc = 1'b1;
            EXTOp = 1'b1;
            ResultSel = `RESULT_MEM;
            MOp = `MOP_LBSEL;
            DestWhen = `DEST_M;
            LateMask = 32'h0;
            LateMask[rs] = 1'b1;
            LateMask[rt] = 1'b1;
        end
    end
endmodule
