`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    00:55:38 11/23/2026 
// Design Name: 
// Module Name:    CCC 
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
module CCC(
    input [31:0] RD1,
    input [31:0] RD2,
    output reg [31:0] CCCResult
    );

    integer i;
    reg [31:0] temp1, temp2;

    always @(*) begin
        temp1 = 32'd32;
        temp2 = 32'd32;
        for (i = 0; i < 32; i = i + 1) begin
            if (RD1[i] == 1'b1) begin
                temp1 = 32'd31 - i;
            end

            if (RD2[i] == 1'b0) begin
                temp2 = 32'd31 - i;
            end
        end

        if (temp1 > temp2) begin
            CCCResult = {RD1[31:16], RD2[15:0]};
        end
        else begin
            CCCResult = {RD2[31:16], RD1[15:0]};
        end
    end

endmodule
