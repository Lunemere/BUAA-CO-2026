`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    20:11:50 11/14/2026 
// Design Name: 
// Module Name:    LWRR 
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
module LWRR(
    input [31:0] Memword,
    input [1:0] low,
    output reg [31:0] ResultLWRR
    );

    reg [63:0] recurrent_word;

	always @(*) begin
		  recurrent_word = {Memword, Memword};
        if (low == 2'b0) begin
            ResultLWRR = Memword;
        end
        else begin
            recurrent_word = recurrent_word >> (8 * low);
            ResultLWRR = recurrent_word[31:0];
        end
	end

endmodule
