`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    17:07:30 11/04/2026 
// Design Name: 
// Module Name:    cabc 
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
module cabc(
    input [31:0] operand1,
    input [31:0] operand2,
    output [31:0] xor_result,
    output equal
    );

	 wire [31:0] cross1;
	 wire [31:0] cross2;
	 
	 assign cross1 = {operand1[23:16], operand2[7:0], operand1[31:24], operand2[15:8]};
	 assign cross2 = {operand2[7:0], operand1[23:16], operand2[31:24], operand1[15:8]};
	 
	 assign xor_result = cross1 ^ cross2;
	 
	 reg [4:0] cnt1;
	 reg [4:0] cnt2;
	 integer i;
	 
	 always @(*) begin
		 cnt1 = 0;
		 cnt2 = 0;
		 for (i = 16; i < 32; i = i + 1) begin
			 cnt1 = cnt1 + ~xor_result[i];
		 end
		 for (i = 0; i < 16; i = i + 1) begin
			 cnt2 = cnt2 + ~xor_result[i];
		 end
	 end
	 
	 assign equal = (cnt1 == cnt2);

endmodule
