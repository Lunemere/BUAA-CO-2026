`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    08:05:17 11/22/2026 
// Design Name: 
// Module Name:    REVCLZ 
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
module REVCLZ(
    input [31:0] RD1,
    input [31:0] RD2,
    input [15:0] imm16,
    output reg [31:0] REVCLZResult
    );

    reg [31:0] rev;
    reg [31:0] clz;
    integer i;

    always @(*) begin
        i = 0;
        for (i = 0; i < 32; i = i + 1) begin
            rev[i] = RD1[31 - i];
        end
        clz = 32'd32;
        for (i = 0; i < 32; i = i + 1) begin
            if (RD2[i] == 1'b1) begin
                clz = 31 - i;
            end
        end

        if (imm16[0] == 1'b0) begin
            REVCLZResult = rev;
        end
        else begin
            REVCLZResult = clz;
        end
    end


endmodule
