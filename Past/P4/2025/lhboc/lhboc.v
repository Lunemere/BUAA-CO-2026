`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    18:02:45 11/04/2026 
// Design Name: 
// Module Name:    lhboc 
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
module lhboc(
    input [31:0] memword,
    output [31:0] lhboc_result
    );
	 
	 reg [5:0] temp1;
	 reg [5:0] temp2;
	 integer i;
	 
	 always @(*) begin
		 temp1 = 0;
		 temp2 = 0;
		 for (i = 0; i < 16; i = i + 1) begin
			 temp1 = temp1 + memword[i];
		 end
		 for (i = 16; i < 32; i = i + 1) begin
			 temp2 = temp2 + memword[i];
		 end
	 end
	 
	 assign lhboc_result = (temp1 >= temp2) ? {{16{memword[15]}}, memword[15:0]} : {{16{memword[31]}}, memword[31:16]};


endmodule
