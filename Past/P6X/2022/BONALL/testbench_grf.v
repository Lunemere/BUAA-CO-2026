`timescale 1ns / 1ps
module testbench_grf;
    reg clk=0, reset=1, WE=0;
    reg [4:0] A1=0, A2=0, A3=0;
    reg [31:0] WD=0;
    wire [31:0] RD1, RD2;
    GRF uut(.clk(clk), .reset(reset), .WE(WE), .A1(A1), .A2(A2), .A3(A3),
            .WD(WD), .WPC(32'h3000), .RD1(RD1), .RD2(RD2));
    always #5 clk=~clk;
    initial begin
        @(negedge clk); reset=0; A1=3; A2=3; A3=3; WD=32'h12345678; WE=1;
        #1;
        if (RD1 !== WD || RD2 !== WD || uut.GRF[3] !== 0) begin
            $display("FAIL GRF internal forwarding"); $finish;
        end
        @(negedge clk); WE=0; #1;
        if (RD1 !== WD) begin $display("FAIL GRF commit"); $finish; end
        A1=0; A2=0; A3=0; WD=32'hffffffff; WE=1; #1;
        if (RD1 !== 0 || RD2 !== 0) begin $display("FAIL GRF zero bypass"); $finish; end
        @(negedge clk); WE=0; #1;
        if (uut.GRF[0] !== 0) begin $display("FAIL GRF zero write"); $finish; end
        $display("PASS GRF"); $finish;
    end
endmodule
