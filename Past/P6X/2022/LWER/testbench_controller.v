`timescale 1ns / 1ps
`include "Defines.vh"
module testbench_controller;
    reg [31:0] Instr, PC;
    wire [4:0] A1, A2, RegAddr;
    wire [1:0] TuseRs, TuseRt, Tnew;
    wire [2:0] ASel, ResultSel, MemSize, NPC_Sel;
    wire [4:0] ALUOp;
    wire ALUSrc, EXTOp;
    wire MemWr, LoadUnsigned, LinkOnlyTaken;
    wire [3:0] CmpOp;
    wire [31:0] EarlyData;
    Controller uut(.Instr(Instr), .PC(PC), .A1(A1), .A2(A2), .RegAddr(RegAddr),
        .TuseRs(TuseRs), .TuseRt(TuseRt), .Tnew(Tnew), .ALUOp(ALUOp), .ASel(ASel),
        .ALUSrc(ALUSrc), .EXTOp(EXTOp), .ResultSel(ResultSel), .EarlyData(EarlyData),
        .MemWr(MemWr), .MemSize(MemSize), .LoadUnsigned(LoadUnsigned),
        .NPC_Sel(NPC_Sel), .CmpOp(CmpOp), .LinkOnlyTaken(LinkOnlyTaken));
    task check;
        input condition;
        begin
            if (condition !== 1'b1) begin
                $display("FAIL Controller instr=%h", Instr); $finish;
            end
        end
    endtask
    initial begin
        PC = 32'h3000;
        Instr = 32'h00221820; #1; // add $3,$1,$2
        check(A1 == 1 && A2 == 2 && RegAddr == 3 && TuseRs == 1 && TuseRt == 1 && Tnew == 1);
        Instr = 32'h00222020; #1; // Same add, only rd changes.
        check(RegAddr == 4 && ALUOp == `ALU_ADD);
        Instr = 32'h34220020; #1; // ori $2,$1,0x20: low six bits match add.
        check(RegAddr == 2 && ALUOp == `ALU_OR && ALUSrc && !EXTOp && TuseRt == `USE_NONE);
        Instr = 32'h8c230004; #1; // lw $3,4($1)
        check(RegAddr == 3 && TuseRs == 1 && TuseRt == 3 && Tnew == 2 && EXTOp && ALUSrc);
        Instr = 32'hac230004; #1; // sw $3,4($1)
        check(RegAddr == 0 && MemWr && TuseRs == 1 && TuseRt == 2);
        Instr = 32'h10230001; #1; // beq $1,$3,+1
        check(TuseRs == 0 && TuseRt == 0 && NPC_Sel == `NPC_BRANCH);
        Instr = 32'h3c031234; #1;
        check(RegAddr == 3 && TuseRs == 3 && TuseRt == 3 && Tnew == 0 && EarlyData == 32'h12340000);
        Instr = 32'h0c000c00; #1;
        check(RegAddr == 31 && EarlyData == 32'h3008 && Tnew == 0);
        PC = 32'h3450; #1; // Only PC changes while jal stays in D.
        check(EarlyData == 32'h3458);
        Instr = 0; #1;
        check(RegAddr == 0 && !MemWr && TuseRs == 3 && TuseRt == 3);
        $display("PASS Controller"); $finish;
    end
endmodule
