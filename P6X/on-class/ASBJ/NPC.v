`timescale 1ns / 1ps
`include "Defines.vh"

module NPC(
    input [31:0] F_PC,
    input [31:0] D_PC,
    input [31:0] Instr,
    input [31:0] Rs,
    input [31:0] Rt,
    input [2:0] NPC_Sel,
    input [3:0] CmpOp,
    output reg Taken,
    output reg [31:0] NextPC
);
    wire [31:0] PC4 = D_PC + 32'd4;
    wire [31:0] BranchPC = PC4 + {{14{Instr[15]}}, Instr[15:0], 2'b00};
    wire [31:0] JumpPC = {PC4[31:28], Instr[25:0], 2'b00};
    wire [4:0] shamt = Instr[4:0];
    wire [31:0] limit = {{16{Instr[15]}}, Instr[15:0]};
    wire [31:0] shifted = $signed(Rs) >>> shamt;

    // New branch conditions go here; Rs and Rt have already been forwarded in the D stage.
    always @(*) begin
        case (CmpOp)
            `CMP_EQ:     Taken = Rs == Rt;
            `CMP_NE:     Taken = Rs != Rt;
            `CMP_LTZ:    Taken = $signed(Rs) < 0;
            `CMP_LEZ:    Taken = $signed(Rs) <= 0;
            `CMP_GTZ:    Taken = $signed(Rs) > 0;
            `CMP_GEZ:    Taken = $signed(Rs) >= 0;
            `CMP_ALWAYS: Taken = 1'b1;
            `CMP_ASBJ:   Taken = shifted == limit;
            default:     Taken = 1'b0;
        endcase
    end

    // The sequential address belongs to the F stage; branch and jump base addresses belong to the D stage, so the two must not be mixed.
    always @(*) begin
        case (NPC_Sel)
            `NPC_BRANCH: NextPC = Taken ? BranchPC : F_PC + 32'd4;
            `NPC_IMM:    NextPC = JumpPC;
            `NPC_REG:    NextPC = Rs;
            `NPC_ASBJ:   NextPC = (Taken) ? F_PC + 32'd4 :
                                    ($signed(shifted) < $signed(limit)) ? BranchPC :
                                    ($signed(shifted) > $signed(limit)) ? PC4 - {{14{Instr[15]}}, Instr[15:0], 2'b00} : F_PC + 32'd4;
            default:     NextPC = F_PC + 32'd4; // NPC_SEQ
        endcase
    end
endmodule
