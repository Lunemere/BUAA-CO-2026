`timescale 1ns / 1ps
`include "Defines.vh"

// D-stage hook for one-off branch/jump instructions (see the add-instruction manual, section 10).
// Rs/Rt are already forwarded; the Controller branch must set TuseRs/TuseRt = USE_D for what it reads.
// Every output keeps the normal behaviour unless a case below changes it.
module DExt(
    input [2:0] DOp,
    input [31:0] Instr,
    input [31:0] D_PC,          // address of this instruction
    input [31:0] F_PC,          // address of its delay slot (= D_PC + 4)
    input [31:0] Rs,
    input [31:0] Rt,
    output reg Jump,            // 1: next fetch address is NextPC instead of the NPC result
    output reg [31:0] NextPC,
    output reg ClearSlot,       // 1: cancel the delay-slot instruction (then Jump=0 continues at D_PC+8)
    output reg WriteOK,         // 0: cancel this instruction's register write
    output reg SetDest,         // 1: write register Dest instead of Controller RegAddr
    output reg [4:0] Dest,
    output reg SetData,         // 1: write Data (Controller must use ResultSel = RESULT_EARLY)
    output reg [31:0] Data
);
    wire [4:0] rs = Instr[25:21];
    wire [4:0] rt = Instr[20:16];
    wire [4:0] rd = Instr[15:11];
    wire [15:0] imm16 = Instr[15:0];
    wire [31:0] SignImm = {{16{imm16[15]}}, imm16};
    wire [31:0] PC4 = D_PC + 32'd4;
    wire [31:0] PC8 = D_PC + 32'd8;
    wire [31:0] BranchPC = PC4 + {SignImm[29:0], 2'b00};   // PC + 4 + (signext(imm) << 2)
    wire [31:0] JumpPC = {PC4[31:28], Instr[25:0], 2'b00};
    reg [31:0] BXALTemp;
    integer i;
    reg n;

    always @(*) begin
        Jump = 1'b0;
        NextPC = F_PC + 32'd4;
        ClearSlot = 1'b0;
        WriteOK = 1'b1;
        SetDest = 1'b0;
        Dest = 5'd0;
        SetData = 1'b0;
        Data = 32'd0;
        n = 1'b0;
        BXALTemp = Rs ^ Rt;
        // CHECKLIST (each of these has cost points before):
        //   * NextPC does nothing unless Jump = 1'b1; Data needs SetData = 1'b1; Dest needs SetDest = 1'b1
        //   * Rs/Rt are UNSIGNED: write $signed(Rs) for >>>, <, >, <=, >=
        //   * "skip the delay slot, go on at PC+8" = ClearSlot = 1'b1 alone (no Jump)
        //   * Controller: Tuse = USE_D for every register read here; SetData needs ResultSel = RESULT_EARLY
        //   * every declaration ends with ';' -- compile once before submitting
        case (DOp)
            // `DOP_XXX: begin
            //     Jump = (condition); NextPC = BranchPC;
            //     ClearSlot = ...; WriteOK = ...; SetData = 1'b1; Data = ...;
            // end
            `DOP_BXAL: begin
                for (i = 0; i < 32; i = i + 1) begin
                    if (BXALTemp[i]) begin
                        n = n ^ 1;
                    end
                end

                if (n) begin
                    SetData = 1'b1;
                    Data = PC4;
                    ClearSlot = 1'b1;
                    NextPC = BranchPC;
                    Jump = 1'b1;
                end
                else begin
                    WriteOK = 1'b0;
                end
            end
            default: ;
        endcase
    end
endmodule
