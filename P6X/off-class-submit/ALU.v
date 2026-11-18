`timescale 1ns / 1ps
`include "Defines.vh"

module ALU(
    input [31:0] operand1,
    input [31:0] operand2,
    input [31:0] Instr,
    input [3:0] ALUOp,
    output reg [31:0] result,
    output reg WriteOK
);
    // Instr 是 E 级指令。新运算需要特殊位域时可直接使用，无须新增端口。
    // 条件写回指令可在自己的 case 内给 WriteOK 赋条件；普通指令保持 1。
    always @(*) begin
        result = 32'd0;
        WriteOK = 1'b1;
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
            default: begin end
        endcase
    end
endmodule
