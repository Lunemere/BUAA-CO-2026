`timescale 1ns / 1ps
`include "Defines.vh"

module mips(
    input clk,
    input reset
);
    /**************** F: instruction fetch ****************/
    wire [31:0] F_PC, F_Instr, F_NextPC;
    wire Stall;

    /**************** D: decode, register read, branch ****************/
    reg D_Valid;
    reg [31:0] D_PC, D_Instr;
    wire [4:0] D_A1, D_A2, D_RegAddr;
    wire [1:0] D_TuseRs, D_TuseRt, D_Tnew;
    wire [4:0] D_ALUOp;
    wire [2:0] D_ASel, D_ResultSel, D_MemSize, D_NPC_Sel;
    wire D_ALUSrc, D_EXTOp;
    wire D_MemWr, D_LoadUnsigned, D_LinkOnlyTaken;
    wire [3:0] D_CmpOp;
    wire D_Taken;
    wire [2:0] D_SlotMode;
    wire D_IsLHOGEZ;
    wire D_ClearSlot = (D_SlotMode == `SLOT_CLEAR_ALWAYS) ||
                       (D_SlotMode == `SLOT_CLEAR_IF_FALSE && !D_Taken) ||
                       (D_SlotMode == `SLOT_CLEAR_IF_TRUE && D_Taken);
    wire [31:0] D_EarlyData, D_Imm, D_RD1, D_RD2, D_Rs, D_Rt;
    wire [1:0] D_FwdRs, D_FwdRt;

    /**************** E: execute ****************/
    reg E_Valid;
    reg [31:0] E_PC, E_Instr, E_RsRaw, E_RtRaw, E_Imm, E_EarlyData;
    reg [4:0] E_A1, E_A2, E_RegAddr;
    reg [1:0] E_Tnew;
    reg [2:0] E_ASel, E_ResultSel, E_MemSize;
    reg [4:0] E_ALUOp;
    reg E_ALUSrc;
    reg E_MemWr, E_LoadUnsigned;
    reg E_IsLHOGEZ;
    wire [31:0] E_Rs, E_Rt, E_Operand1, E_Operand2, E_ALUResult;
    wire E_WriteOK;
    wire [1:0] E_FwdRs, E_FwdRt;

    /**************** M: memory access ****************/
    reg M_Valid;
    reg [31:0] M_PC, M_Instr, M_Result, M_RsRaw, M_RtRaw;
    reg [4:0] M_A1, M_A2, M_RegAddr;
    reg [1:0] M_Tnew;
    reg [2:0] M_ResultSel, M_MemSize;
    reg M_MemWr, M_LoadUnsigned;
    reg M_IsLHOGEZ;
    wire [31:0] M_Rs, M_Rt, M_MemData;
    wire [31:0] M_LHOGEZData;
    wire [4:0] M_LHOGEZRegAddr;
    wire [1:0] M_FwdRs, M_FwdRt;

    /**************** W: write back ****************/
    reg W_Valid;
    reg [31:0] W_PC, W_Instr, W_Result;
    reg [4:0] W_RegAddr;
    wire W_WE = W_Valid && (W_RegAddr != 0);

    PC PC(.clk(clk), .reset(reset), .en(!Stall), .NPC(F_NextPC), .PC(F_PC));
    IM IM(.Addr(F_PC), .Insn(F_Instr));

    // Resolve the delay slot only when D can advance with its forwarded operands.
    always @(posedge clk) begin
        if (reset || (!Stall && D_ClearSlot)) begin
            D_Valid <= 1'b0;
            D_PC <= 32'd0;
            D_Instr <= 32'd0;
        end
        else if (!Stall) begin
            D_Valid <= 1'b1;
            D_PC <= F_PC;
            D_Instr <= F_Instr;
        end
    end

    Controller Controller(
        .Instr(D_Instr), .PC(D_PC),
        .A1(D_A1), .A2(D_A2), .RegAddr(D_RegAddr),
        .TuseRs(D_TuseRs), .TuseRt(D_TuseRt), .Tnew(D_Tnew),
        .ALUOp(D_ALUOp), .ASel(D_ASel), .ALUSrc(D_ALUSrc), .EXTOp(D_EXTOp),
        .ResultSel(D_ResultSel), .EarlyData(D_EarlyData),
        .MemWr(D_MemWr), .MemSize(D_MemSize), .LoadUnsigned(D_LoadUnsigned),
        .NPC_Sel(D_NPC_Sel), .CmpOp(D_CmpOp), .LinkOnlyTaken(D_LinkOnlyTaken),
        .SlotMode(D_SlotMode), .IsLHOGEZ(D_IsLHOGEZ)
    );
    GRF GRF(
        .A1(D_A1), .A2(D_A2), .A3(W_RegAddr), .WD(W_Result), .WPC(W_PC),
        .clk(clk), .reset(reset), .WE(W_WE), .RD1(D_RD1), .RD2(D_RD2)
    );
    EXT EXT(.imm16(D_Instr[15:0]), .EXTOp(D_EXTOp), .imm32(D_Imm));

    // All D-stage forwarding sources are register outputs; E_EarlyData was latched at the previous edge.
    assign D_Rs = (D_FwdRs == `FWD_E) ? E_EarlyData : // use the A to represent the address and Rs for the data
                  (D_FwdRs == `FWD_M) ? M_Result :
                  (D_FwdRs == `FWD_W) ? W_Result : D_RD1;
    assign D_Rt = (D_FwdRt == `FWD_E) ? E_EarlyData :
                  (D_FwdRt == `FWD_M) ? M_Result :
                  (D_FwdRt == `FWD_W) ? W_Result : D_RD2;
    NPC NPC(
        .F_PC(F_PC), .D_PC(D_PC), .Instr(D_Instr), .Rs(D_Rs), .Rt(D_Rt),
        .NPC_Sel(D_NPC_Sel), .CmpOp(D_CmpOp), .Taken(D_Taken), .NextPC(F_NextPC)
    );

    // D -> E: on stall a bubble is inserted, while instructions already in E/M/W keep running.
    always @(posedge clk) begin
        if (reset || Stall) begin
            E_Valid <= 1'b0;
            E_PC <= 32'd0;
            E_Instr <= 32'd0;
            E_RsRaw <= 32'd0;
            E_RtRaw <= 32'd0;
            E_Imm <= 32'd0;
            E_EarlyData <= 32'd0;
            E_A1 <= 5'd0;
            E_A2 <= 5'd0;
            E_RegAddr <= 5'd0;
            E_Tnew <= 2'd0;
            E_ASel <= `A_RS;
            E_ResultSel <= `RESULT_ALU;
            E_MemSize <= `MEM_WORD;
            E_ALUOp <= `ALU_ADD;
            E_ALUSrc <= 1'b0;
            E_MemWr <= 1'b0;
            E_LoadUnsigned <= 1'b0;
            E_IsLHOGEZ <= 1'b0;
        end
        else begin
            E_Valid <= D_Valid;
            E_PC <= D_PC;
            E_Instr <= D_Instr;
            E_RsRaw <= D_Rs;
            E_RtRaw <= D_Rt;
            E_Imm <= D_Imm;
            E_EarlyData <= D_EarlyData;
            E_A1 <= D_A1;
            E_A2 <= D_A2;
            // Conditional link is decided in the D stage, so later hazard checks see the actual destination register.
            E_RegAddr <= (D_LinkOnlyTaken && !D_Taken) ? 5'd0 : D_RegAddr;
            E_Tnew <= D_Tnew;
            E_ASel <= D_ASel;
            E_ResultSel <= D_ResultSel;
            E_MemSize <= D_MemSize;
            E_ALUOp <= D_ALUOp;
            E_ALUSrc <= D_ALUSrc;
            E_MemWr <= D_MemWr;
            E_LoadUnsigned <= D_LoadUnsigned;
            E_IsLHOGEZ <= D_IsLHOGEZ;
        end
    end

    assign E_Rs = (E_FwdRs == `FWD_M) ? M_Result :
                  (E_FwdRs == `FWD_W) ? W_Result : E_RsRaw;
    assign E_Rt = (E_FwdRt == `FWD_M) ? M_Result :
                  (E_FwdRt == `FWD_W) ? W_Result : E_RtRaw;
    assign E_Operand1 = (E_ASel == `A_SHAMT) ? {27'd0, E_Instr[10:6]} :
                        (E_ASel == `A_PC) ? E_PC :
                        (E_ASel == `A_ZERO) ? 32'd0 : E_Rs;
    assign E_Operand2 = E_ALUSrc ? E_Imm : E_Rt;
    ALU ALU(
        .operand1(E_Operand1), .operand2(E_Operand2), .Instr(E_Instr),
        .ALUOp(E_ALUOp), .result(E_ALUResult), .WriteOK(E_WriteOK)
    );

    // E -> M: result, real destination register and operands are pipelined together.
    always @(posedge clk) begin
        if (reset) begin
            M_Valid <= 1'b0;
            M_PC <= 32'd0;
            M_Instr <= 32'd0;
            M_Result <= 32'd0;
            M_RsRaw <= 32'd0;
            M_RtRaw <= 32'd0;
            M_A1 <= 5'd0;
            M_A2 <= 5'd0;
            M_RegAddr <= 5'd0;
            M_Tnew <= 2'd0;
            M_ResultSel <= `RESULT_ALU;
            M_MemSize <= `MEM_WORD;
            M_MemWr <= 1'b0;
            M_LoadUnsigned <= 1'b0;
            M_IsLHOGEZ <= 1'b0;
        end
        else begin
            M_Valid <= E_Valid;
            M_PC <= E_PC;
            M_Instr <= E_Instr;
            M_Result <= (E_ResultSel == `RESULT_EARLY) ? E_EarlyData : E_ALUResult;
            M_RsRaw <= E_Rs;
            M_RtRaw <= E_Rt;
            M_A1 <= E_A1;
            M_A2 <= E_A2;
            M_RegAddr <= E_WriteOK ? E_RegAddr : 5'd0;
            M_Tnew <= (E_Tnew == 0) ? 2'd0 : E_Tnew - 2'd1;
            M_ResultSel <= E_ResultSel;
            M_MemSize <= E_MemSize;
            M_MemWr <= E_MemWr;
            M_LoadUnsigned <= E_LoadUnsigned;
            M_IsLHOGEZ <= E_IsLHOGEZ;
        end
    end

    // W -> M supplies the late-arriving value, so a sw right after lw (data dependence only) needs no stall.
    // M_Rs and M_Instr are also kept, making it easy to add instructions that check source values/special bit fields in the M stage.
    assign M_Rs = (M_FwdRs == `FWD_W) ? W_Result : M_RsRaw;
    assign M_Rt = (M_FwdRt == `FWD_W) ? W_Result : M_RtRaw;
    DM DM(
        .Addr(M_Result), .WD(M_Rt), .PC(M_PC), .WE(M_Valid && M_MemWr),
        .MemSize(M_MemSize), .LoadUnsigned(M_LoadUnsigned),
        .clk(clk), .reset(reset), .Data(M_MemData)
    );

    LHOGEZ LHOGEZ(
        .rt(M_A2), .memHalf(M_MemData[15:0]), .M_PC(M_PC),
        .M_LHOGEZRegAddr(M_LHOGEZRegAddr), .M_LHOGEZData(M_LHOGEZData)
    );

    // M -> W: forwarding is allowed only after the memory result reaches the W register.
    always @(posedge clk) begin
        if (reset) begin
            W_Valid <= 1'b0;
            W_PC <= 32'd0;
            W_Instr <= 32'd0;
            W_Result <= 32'd0;
            W_RegAddr <= 5'd0;
        end
        else begin
            W_Valid <= M_Valid;
            W_PC <= M_PC;
            W_Instr <= M_Instr;
            W_Result <= (M_ResultSel == `RESULT_LHOGEZ) ? M_LHOGEZData :
                        (M_ResultSel == `RESULT_MEM) ? M_MemData : M_Result;
            W_RegAddr <= (M_ResultSel == `RESULT_LHOGEZ) ? M_LHOGEZRegAddr : M_RegAddr;
        end
    end

    Hazard Hazard(
        .D_A1(D_A1), .D_A2(D_A2), .D_TuseRs(D_TuseRs), .D_TuseRt(D_TuseRt),
        .E_A1(E_A1), .E_A2(E_A2), .E_RegAddr(E_RegAddr), .E_Tnew(E_Tnew), .E_IsLHOGEZ(E_IsLHOGEZ),
        .M_A1(M_A1), .M_A2(M_A2), .M_RegAddr(M_RegAddr), .M_Tnew(M_Tnew), .M_IsLHOGEZ(M_IsLHOGEZ),
        .W_RegAddr(W_RegAddr), .Stall(Stall),
        .D_FwdRs(D_FwdRs), .D_FwdRt(D_FwdRt),
        .E_FwdRs(E_FwdRs), .E_FwdRt(E_FwdRt),
        .M_FwdRs(M_FwdRs), .M_FwdRt(M_FwdRt)
    );
endmodule
