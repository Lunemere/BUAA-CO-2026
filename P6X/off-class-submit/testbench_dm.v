`timescale 1ns / 1ps
`include "Defines.vh"
module testbench_dm;
    reg clk=0, reset=1, WE=0, LoadUnsigned=0;
    reg [31:0] Addr=0, WD=0;
    reg [1:0] MemSize=`MEM_WORD;
    wire [31:0] Data;
    DM uut(.clk(clk), .reset(reset), .WE(WE), .Addr(Addr), .WD(WD), .PC(32'h3000),
           .MemSize(MemSize), .LoadUnsigned(LoadUnsigned), .Data(Data));
    always #5 clk=~clk;
    task check;
        input [31:0] expected;
        begin
            #1;
            if (Data !== expected) begin
                $display("FAIL DM got=%h expected=%h", Data, expected); $finish;
            end
        end
    endtask
    initial begin
        @(negedge clk); reset=0; Addr=32'h2ffc; WD=32'h89abcdef; WE=1;
        @(negedge clk); WE=0; check(32'h89abcdef);
        MemSize=`MEM_BYTE; Addr=32'h2ffd; check(32'hffffffcd);
        LoadUnsigned=1; check(32'hcd);
        MemSize=`MEM_HALF; Addr=32'h2ffe; LoadUnsigned=0; check(32'hffff89ab);
        WD=32'h1234; WE=1;
        @(negedge clk); WE=0; Addr=32'h2ffc; MemSize=`MEM_WORD; check(32'h1234cdef);
        reset=1;
        @(negedge clk); reset=0; check(0);
        $display("PASS DM"); $finish;
    end
endmodule
