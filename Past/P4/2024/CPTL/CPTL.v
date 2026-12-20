`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    19:19:45 11/04/2026 
// Design Name: 
// Module Name:    CPTL 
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
module CPTL(
    input [31:0] operand1,
    output has6ones
    );
	 
	 reg has;
	 integer i;
	 
	 always @(*) begin
		 has = 0;
		 for (i = 0; i < 13; i = i + 1) begin
			 if (operand1[i +: 6] == 6'b111111) begin
				 has = 1;
			 end
		 end
	 end
	 
	 assign has6ones = has;


endmodule
