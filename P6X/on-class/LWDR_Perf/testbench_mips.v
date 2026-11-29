`timescale 1ns / 1ps
module testbench_mips;
    reg clk=0;
    reg reset=1;
    mips uut(.clk(clk), .reset(reset));
    always #5 clk=~clk;
    initial begin
        repeat (2) @(negedge clk);
        reset=0;
        #20000;
        $finish;
    end
endmodule
