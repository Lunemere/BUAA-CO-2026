`timescale 1ns / 1ps
`include "Defines.vh"

module ALU(
    input [31:0] operand1,
    input [31:0] operand2,
    input [31:0] Instr,
    input [4:0] ALUOp,
    output reg [31:0] result,
    output reg WriteOK,
    // Destination decided in E: set Controller DestWhen = DEST_E and LateMask.
    output reg SetDest,
    output reg [4:0] Dest
);
    // Instr is the E-stage instruction. New operations that need special bit fields can use it directly without adding ports.
    // Conditional write-back instructions can assign a condition to WriteOK inside their own case; ordinary instructions keep it at 1.
    always @(*) begin
        result = 32'd0;
        WriteOK = 1'b1;
        SetDest = 1'b0;
        Dest = 5'd0;
        case (ALUOp)
            `ALU_ADD:  result = operand1 + operand2;
            `ALU_SUB:  result = operand1 - operand2;
            `ALU_OR:   result = operand1 | operand2;
            `ALU_AND:  result = operand1 & operand2;
            `ALU_XOR:  result = operand1 ^ operand2;
            `ALU_NOR:  result = ~(operand1 | operand2);
            `ALU_SLT:  result = {31'd0, $signed(operand1) < $signed(operand2)};
            `ALU_SLTU: result = {31'd0, operand1 < operand2};
            `ALU_SLL:  result = operand2 << operand1[4:0];
            `ALU_SRL:  result = operand2 >> operand1[4:0];
            `ALU_SRA:  result = $signed(operand2) >>> operand1[4:0];
            `ALU_LWX: result = (operand1 + (operand2 << Instr[10:6])) & 32'hffff_fffc;
            default: begin end
        endcase
    end
endmodule
