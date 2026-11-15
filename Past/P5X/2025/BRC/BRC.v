`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    02:07:25 11/15/2026 
// Design Name: 
// Module Name:    BRC 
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
module BRC(
    input [31:0] RD1,
    input [31:0] RD2,
    output reg [31:0] BRCResult
    );

    wire [4:0] temp = RD1[4:0];

    integer i;
    reg [3:0] ones;

    always @(*) begin
        ones = 0;
        if (temp < 25) begin
            for (i = 0; i < 8; i = i + 1) begin
                ones = ones + RD2[temp + i];
            end

            if (ones % 2 == 0) begin
                for (i = 0; i < 32; i = i + 1) begin
                    BRCResult[i] = RD2[31 - i];
                end
            end
            else begin
                BRCResult = RD2;
            end
        end
        else begin
            BRCResult = RD2;
        end
    end

endmodule
