`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    03:51:54 11/15/2026 
// Design Name: 
// Module Name:    LHBOC 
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
module LHBOC(
    input [31:0] Memword,
    output reg [31:0] LHBOCResult
    );

	 integer temp1;
	 integer temp2;
	 integer i;
	 
	 always @(*) begin
		 temp1 = 0;
		 temp2 = 0;
		 for (i = 0; i < 16; i = i + 1) begin
			 temp1 = temp1 + Memword[i];
			 temp2 = temp2 + Memword[i + 16];
		 end
		 
		 if (temp1 >= temp2) begin
			 LHBOCResult = {{16{Memword[15]}}, Memword[15:0]};
		 end
		 else begin
			 LHBOCResult = {{16{Memword[31]}}, Memword[31:16]};
		 end
	 end
	 
	 

endmodule
