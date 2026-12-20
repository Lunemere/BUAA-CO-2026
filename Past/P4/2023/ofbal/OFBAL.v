`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    04:38:38 11/07/2026 
// Design Name: 
// Module Name:    OFBAL 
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
module OFBAL(
    input [31:0] operand1,
    input [31:0] operand2,
    output equal
    );
	 
	 wire [32:0] sum = {operand1[31], operand1} + {operand2[31], operand2};
	 wire [32:0] diff = {operand1[31], operand1} - {operand2[31], operand2};
	 
	 assign equal = (sum[32] == sum[31] && diff[32] == diff[31]);

endmodule
