`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    19:46:55 11/06/2026 
// Design Name: 
// Module Name:    IBS 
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
module IBS(
    input [31:0] operand2,
    output equal
    );
	 
	 integer i;
	 
	 reg equal_reg;
	 
	 always @(*) begin
		 equal_reg = 1'b1;
		 for (i = 0; i < 16; i = i + 1) begin
			 if (operand2[i] != operand2[31 - i]) begin
				 equal_reg = 1'b0;
			 end
		 end
	 end
	 
	 assign equal = equal_reg;


endmodule
