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
    output reg [3:0] ALUOp,
    output reg [1:0] ASel,
    output reg ALUSrc,
    output reg EXTOp,
    output reg [1:0] ResultSel,
    output reg [31:0] EarlyData,
    output reg MemWr,
    output reg [1:0] MemSize,
    output reg LoadUnsigned,
    output reg [1:0] NPC_Sel,
    output reg [2:0] CmpOp,
    output reg LinkOnlyTaken
);
    wire [5:0] OpCode = Instr[31:26];
    wire [5:0] Funct = Instr[5:0];
    wire [4:0] rs = Instr[25:21];
    wire [4:0] rt = Instr[20:16];
    wire [4:0] rd = Instr[15:11];

    // 指令编码。R 型同时检查高 6 位 OpCode 和低 6 位 Funct。
    wire IsAdd = (OpCode == 6'b000000) && (Funct == 6'b100000);
    wire IsSub = (OpCode == 6'b000000) && (Funct == 6'b100010);
    wire IsAnd = (OpCode == 6'b000000) && (Funct == 6'b100100);
    wire IsJr  = (OpCode == 6'b000000) && (Funct == 6'b001000);

    // 以下指令只看 OpCode，低 6 位属于立即数或跳转目标。
    wire IsOri = (OpCode == 6'b001101);
    wire IsLui = (OpCode == 6'b001111);
    wire IsLw  = (OpCode == 6'b100011);
    wire IsSw  = (OpCode == 6'b101011);
    wire IsBeq = (OpCode == 6'b000100);
    wire IsJ   = (OpCode == 6'b000010);
    wire IsJal = (OpCode == 6'b000011);

    // Tnew 从 E 级计数。ALU 结果在 M 级可转发，访存结果在 W 级可转发。
    assign Tnew = (RegAddr == 0) ? 2'd0 :
                  (ResultSel == `RESULT_MEM) ? 2'd2 :
                  (ResultSel == `RESULT_ALU) ? 2'd1 : 2'd0;

    always @(*) begin
        // nop 和未识别的编码使用这些默认值。RegAddr=0 表示不写寄存器。
        A1 = rs;
        A2 = rt;
        RegAddr = 5'd0;
        TuseRs = `USE_NONE; // indicate when to use Rs
        TuseRt = `USE_NONE;
        ALUOp = `ALU_ADD;
        ASel = `A_RS;    // ALU 第一个输入取 rs
        ALUSrc = 1'b0;   // ALU 第二个输入取 rt
        EXTOp = 1'b0;    // 决定是否符号扩展
        ResultSel = `RESULT_ALU;
        EarlyData = PC + 32'd8;
        MemWr = 1'b0;
        MemSize = `MEM_WORD;
        LoadUnsigned = 1'b0;
        NPC_Sel = `NPC_SEQ;
        CmpOp = `CMP_EQ;
        LinkOnlyTaken = 1'b0;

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
            ALUSrc = 1'b1; // 第二个操作数取立即数
            EXTOp = 1'b0;  // 零扩展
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
            EXTOp = 1'b1; // 地址 = rs + 符号扩展的 offset
            MemSize = `MEM_WORD;
            RegAddr = rt;
            ResultSel = `RESULT_MEM;
        end
        else if (IsSw) begin // sw rt, offset(rs)
            TuseRs = `USE_E; // E 级用 rs 算地址
            TuseRt = `USE_M; // M 级用 rt 写内存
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
    end
endmodule
