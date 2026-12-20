`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    05:37:40 11/04/2026 
// Design Name: 
// Module Name:    spe 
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
module spe(
    input [31:0] operand1,
    input [31:0] operand2,
    output [31:0] result
    );

	 wire [4:0] temp;
	 wire [7:0] rt_part;
	 reg [31:0] rev;
	 
	 assign temp = operand1[4:0];
	 assign rt_part = operand2[temp +: 8];
	 
	 integer i;
	 
	 always @(*) begin
		 for (i = 0; i < 32; i = i + 1) begin
			 rev[i] = operand2[31 - i];
		 end
	 end
	 
	 assign result = (temp < 25 && ~^rt_part) ? rev : operand2;

endmodule
