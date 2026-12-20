`timescale 1ns / 1ps
module testbench_pc;
    reg clk=0, reset=1, en=0;
    reg [31:0] NPC=32'h3450;
    wire [31:0] PC;
    PC uut(.clk(clk), .reset(reset), .en(en), .NPC(NPC), .PC(PC));
    always #5 clk=~clk;
    initial begin
        @(negedge clk);
        if (PC !== 32'h3000) begin $display("FAIL PC reset"); $finish; end
        reset=0; en=1;
        @(negedge clk);
        if (PC !== 32'h3450) begin $display("FAIL PC enable"); $finish; end
        en=0; NPC=32'h5678;
        @(negedge clk);
        if (PC !== 32'h3450) begin $display("FAIL PC hold"); $finish; end
        reset=1;
        @(negedge clk);
        if (PC !== 32'h3000) begin $display("FAIL PC reset priority"); $finish; end
        $display("PASS PC"); $finish;
    end
endmodule
