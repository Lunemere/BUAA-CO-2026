`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    04:14:47 11/22/2026 
// Design Name: 
// Module Name:    ADDOI 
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
module ADDOI(
    input [31:0] RD1,
    input [31:0] imm,
    output reg [31:0] ADDOIResult
    );
    wire [31:0] temp = RD1 + imm;
    reg [31:0] magnitude;

    always @(*) begin
        if ($signed(temp) > 0) begin
            ADDOIResult = {1'b1, temp[30:0]};
        end
        else begin
            magnitude = -temp;
            ADDOIResult = {1'b0, magnitude[30:0]};
        end
    end

endmodule
