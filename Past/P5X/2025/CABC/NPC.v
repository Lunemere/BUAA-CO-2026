`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    06:49:58 11/03/2026 
// Design Name: 
// Module Name:    NPC 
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
module NPC(
    input [31:0] PC,
	input [31:0] RD,
    input [15:0] imm16,
    input [25:0] imm26,
    input [2:0] NPC_Sel,
	input [31:0] EPC,
    input zero,
	input Equal,
    output [31:0] NPC
    );

	parameter PCPLUS4 = 3'b000,
				IMM16 = 3'b001,
				IMM26 = 3'b010,
				PCRD = 3'b011,
				ERET = 3'b100,
				EPC1 = 3'b101,
				CABC = 3'b110;
				
	wire [31:0] NPC_PCPLUS4;
	wire [31:0] sign_ext;
	wire [31:0] NPC_imm16;
	wire [31:0] NPC_imm26;
	wire [31:0] NPC_CABC;
				
	assign NPC_PCPLUS4 = PC + 32'h00000004;
	assign sign_ext = {{14{imm16[15]}}, imm16, 2'b00};
	assign NPC_imm16 = NPC_PCPLUS4 + sign_ext;
	assign NPC_imm26 = {NPC_PCPLUS4[31:28], imm26, 2'b00};
	assign NPC_CABC = (Equal) ? NPC_imm16 : NPC_PCPLUS4;

	assign NPC = (NPC_Sel == CABC) ? NPC_CABC :
				(NPC_Sel == ERET) ? EPC :
				(NPC_Sel == EPC1) ? 32'h4180 :
				(NPC_Sel == PCRD) ? RD :
				(NPC_Sel == PCPLUS4) ? NPC_PCPLUS4 :
				(NPC_Sel == IMM26) ? NPC_imm26 :
				(NPC_Sel == IMM16 && zero) ? NPC_imm16 : NPC_PCPLUS4;
					
endmodule
