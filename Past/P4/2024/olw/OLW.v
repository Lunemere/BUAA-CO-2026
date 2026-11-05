`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    19:54:55 11/04/2026 
// Design Name: 
// Module Name:    OLW 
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
module OLW(
    input [31:0] memword,
    output notdecline
    );
	 
	 reg nodecline;
	 integer i;
	 
	 always @(*) begin
		 nodecline = 1;
		 for (i = 0; i < 31; i = i + 1) begin
			 if (memword[i + 1] == 1 && memword[i] == 0) begin
				 nodecline = 0;
			 end
		 end
	 end
	 
	 assign notdecline = nodecline;

endmodule
