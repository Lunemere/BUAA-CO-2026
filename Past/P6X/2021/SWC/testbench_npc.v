`timescale 1ns / 1ps
`include "Defines.vh"
module testbench_npc;
    reg [31:0] F_PC, D_PC, Instr, Rs, Rt;
    reg [1:0] NPC_Sel;
    reg [2:0] CmpOp;
    wire Taken;
    wire [31:0] NextPC;
    NPC uut(.F_PC(F_PC), .D_PC(D_PC), .Instr(Instr), .Rs(Rs), .Rt(Rt),
            .NPC_Sel(NPC_Sel), .CmpOp(CmpOp), .Taken(Taken), .NextPC(NextPC));
    task check;
        input [31:0] expected;
        begin
            #1;
            if (NextPC !== expected) begin
                $display("FAIL NPC got=%h expected=%h", NextPC, expected); $finish;
            end
        end
    endtask
    initial begin
        F_PC=32'h3100; D_PC=32'h3000; Instr=32'h1000ffff;
        Rs=1; Rt=1; CmpOp=`CMP_EQ; NPC_Sel=`NPC_SEQ; check(32'h3104);
        NPC_Sel=`NPC_BRANCH; check(32'h3000);
        Rt=2; check(32'h3104);
        CmpOp=`CMP_NE; check(32'h3000);
        Rs=32'hffffffff; CmpOp=`CMP_LTZ; check(32'h3000);
        CmpOp=`CMP_GEZ; check(32'h3104);
        Rs=0; CmpOp=`CMP_LEZ; check(32'h3000);
        CmpOp=`CMP_GTZ; check(32'h3104);
        CmpOp=`CMP_ALWAYS; check(32'h3000);
        Rs=32'h3450; NPC_Sel=`NPC_REG; check(32'h3450);
        D_PC=32'h0ffffffc; Instr=32'h08000001; NPC_Sel=`NPC_IMM; check(32'h10000004);
        $display("PASS NPC"); $finish;
    end
endmodule
