`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    07:15:37 11/07/2026 
// Design Name: 
// Module Name:    GSB 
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
module GSB(
    input [31:0] Addr,
    input [31:0] word,
	 input [31:0] operand2,
    output reg [31:0] output_result
    );
	 
	 wire [1:0] b = Addr[1:0];
	 wire [7:0] m = word[8 * b +: 8];
	 
	 wire [7:0] g3;
	 wire [7:0] g2;
	 wire [7:0] g1;
	 wire [7:0] g0;
	 wire [7:0] out;
	 
	 gray gray (
    .in(operand2[31:24]), 
    .out(g3)
    );
	 
	 gray gray1 (
    .in(operand2[23:16]), 
    .out(g2)
    );
	 
	 gray gray2 (
    .in(operand2[15:8]), 
    .out(g1)
    );
	 
	 gray gray3 (
    .in(operand2[7:0]), 
    .out(g0)
    );
	 
	 gray gray4 (
    .in(operand2[8 * b +: 8]), 
    .out(out)
    );
	 
	 always @(*) begin
		 output_result = word;
		 if (g3 == m || g2 == m || g1 == m || g0 == m) begin
			 output_result[8 * b +: 8] = out;
		 end
		 else begin
			 output_result[8 * b +: 8] = 8'hff;
		 end
	 end
	


endmodule
