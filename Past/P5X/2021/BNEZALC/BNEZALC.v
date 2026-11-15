`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    08:31:15 11/14/2026 
// Design Name: 
// Module Name:    BNEZALC 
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
module BNEZALC(
    input [5:0] OpCode,
    input [4:0] rt,
    input [15:0] imm16,
    input [31:0] RD1,
    input [31:0] PC,
    output IsBNEZALC,
    output RIBNEZALC,
    output [31:0] NextPC,
    output [31:0] DataBNEZALC,
    output WEBNEZALC
    );
	 
	 assign RIBNEZALC = (OpCode == 6'h1 && rt != 5'h13);
	 assign IsBNEZALC = OpCode == 6'h1;
	 
	 wire [31:0] next = PC + 32'h4;
	 
	 assign NextPC = (RD1 == 32'h0) ? next : next + {{14{imm16[15]}}, imm16, 2'b0};
	 assign DataBNEZALC = next;
	 assign WEBNEZALC = (RD1 != 0);


endmodule
