`timescale 1ns / 1ps
module GRF(
    input [4:0] A1,
    input [4:0] A2,
    input [4:0] A3,
    input [4:0] Read3,
    input [31:0] WD,
    input [31:0] WPC,
    input clk,
    input reset,
    input WE,
    output [31:0] RD1,
    output [31:0] RD3,
    output [31:0] RD2
);
    reg [31:0] GRF [0:31];
    integer i;
    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 32; i = i + 1) GRF[i] <= 32'd0;
        end
        else if (WE && A3 != 0) begin
            GRF[A3] <= WD;
            $display("%d@%h: $%d <= %h", $time, WPC, A3, WD);
        end
    end

    // W -> D internal forwarding; $0 takes priority over forwarding and is always zero.
    assign RD1 = (A1 == 0) ? 32'd0 :
                 (WE && !reset && A1 == A3) ? WD : GRF[A1];
    assign RD2 = (A2 == 0) ? 32'd0 :
                 (WE && !reset && A2 == A3) ? WD : GRF[A2];
    assign RD3 = (Read3 == 0) ? 32'd0 :
                 (WE && !reset && Read3 == A3) ? WD : GRF[Read3];
endmodule
