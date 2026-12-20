`timescale 1ns / 1ps
`include "Defines.vh"
module testbench_alu;
    reg [31:0] operand1, operand2, Instr;
    reg [4:0] ALUOp;
    wire [31:0] result;
    wire WriteOK;
    ALU uut(.operand1(operand1), .operand2(operand2), .Instr(Instr),
            .ALUOp(ALUOp), .result(result), .WriteOK(WriteOK));
    task check;
        input [4:0] op;
        input [31:0] a, b, expected;
        begin
            ALUOp = op; operand1 = a; operand2 = b; #1;
            if (result !== expected || WriteOK !== 1'b1) begin
                $display("FAIL ALU op=%d got=%h expected=%h", op, result, expected);
                $finish;
            end
        end
    endtask
    initial begin
        Instr = 0;
        check(`ALU_ADD, 32'h7fffffff, 1, 32'h80000000);
        check(`ALU_SUB, 0, 1, 32'hffffffff);
        check(`ALU_OR, 32'hf0, 32'h0f, 32'hff);
        check(`ALU_AND, 32'hf0, 32'h3f, 32'h30);
        check(`ALU_XOR, 32'hf0, 32'h3f, 32'hcf);
        check(`ALU_NOR, 32'hf0, 32'h0f, 32'hffffff00);
        check(`ALU_SLT, 32'hffffffff, 1, 1);
        check(`ALU_SLTU, 32'hffffffff, 1, 0);
        check(`ALU_SLL, 31, 1, 32'h80000000);
        check(`ALU_SRL, 31, 32'h80000000, 1);
        check(`ALU_SRA, 31, 32'h80000000, 32'hffffffff);
        $display("PASS ALU"); $finish;
    end
endmodule
