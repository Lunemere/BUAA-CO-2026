`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    03:10:53 11/15/2026 
// Design Name: 
// Module Name:    CABC 
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies: 
//
// Revision: 
// Revision 0.01 - File Created
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////
module CABC(
    input [31:0] RD1,
    input [31:0] RD2,
    output Equal,
    output [31:0] xor_result
    );

    wire [31:0] cross1 = {RD1[23:16], RD2[7:0], RD1[31:24], RD2[15:8]};
    wire [31:0] cross2 = {RD2[7:0], RD1[23:16], RD2[31:24], RD1[15:8]};

    assign xor_result = cross1 ^ cross2;

    integer cnt1;
    integer cnt2;
    integer i;

    always @(*) begin
        cnt1 = 0;
        cnt2 = 0;
        for (i = 0; i < 16; i = i + 1) begin
            cnt1 = cnt1 + xor_result[i + 16];
            cnt2 = cnt2 + xor_result[i];
        end
    end

    assign Equal = cnt1 == cnt2;

endmodule
