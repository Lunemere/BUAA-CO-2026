`timescale 1ns / 1ps
module GRF(
    input [4:0] A1,
    input [4:0] A2,
    input [4:0] A3, A4,
    input [31:0] WD2,
    input WE2,
    input [31:0] WD,
    input [31:0] WPC,
    input clk,
    input reset,
    input WE,
    output [31:0] RD1,
    output [31:0] RD2
);
    reg [31:0] GRF [0:31];
    integer i;
    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 32; i = i + 1) GRF[i] <= 32'd0;
        end
        else begin
            // Suppress the losing write when the two destinations coincide.
            if (WE2 && A4 != 0 && !(WE && A3 == A4)) begin
                GRF[A4] <= WD2;
                $display("%d@%h: $%d <= %h", $time, WPC, A4, WD2);
            end
            if (WE && A3 != 0) begin
                GRF[A3] <= WD;
                $display("%d@%h: $%d <= %h", $time, WPC, A3, WD);
            end
        end
    end

    // W -> D internal forwarding; $0 takes priority over forwarding and is always zero.
    assign RD1 = (A1 == 0) ? 32'd0 :
                 (WE && !reset && A1 == A3) ? WD :
                 (WE2 && !reset && A1 == A4) ? WD2 : GRF[A1];
    assign RD2 = (A2 == 0) ? 32'd0 :
                 (WE && !reset && A2 == A3) ? WD :
                 (WE2 && !reset && A2 == A4) ? WD2 : GRF[A2];
endmodule
