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
    reg [2:0] cnt;
    integer i;
    reg [7:0] a, b;
    // Instr is the E-stage instruction. New operations that need special bit fields can use it directly without adding ports.
    // Conditional write-back instructions can assign a condition to WriteOK inside their own case; ordinary instructions keep it at 1.
    always @(*) begin
        cnt = 3'd0;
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
            `ALU_PMAXB: begin
                for (i = 0; i < 4; i = i + 1) begin
                    a = operand1[8 * i +: 8];
                    b = operand2[8 * i +: 8];
                    if ($signed(b) > $signed(a)) begin
                        result[8 * i +: 8] = b;
                        cnt = cnt + 1;
                    end
                    else begin
                        result[8 * i +: 8] = a;
                    end
                end
                SetDest = 1'b1;
                if (cnt >= 3'd2) begin
                    Dest = Instr[15:11];
                end
                else begin
                    Dest = Instr[15:11] ^ 5'b00001;
                end
            end
            default: begin end
        endcase
    end
endmodule
