`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   00:03:43 11/04/2026
// Design Name:   NPC
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench_npc.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: NPC
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_npc;

	// Inputs
	reg [31:0] PC;
	reg [31:0] RD;
	reg [15:0] imm16;
	reg [25:0] imm26;
	reg [2:0] NPC_Sel;
	reg zero;

	// Outputs
	wire [31:0] NPC;

	// Instantiate the Unit Under Test (UUT)
	NPC uut (
		.PC(PC), 
		.RD(RD),
		.imm16(imm16), 
		.imm26(imm26), 
		.NPC_Sel(NPC_Sel), 
		.zero(zero), 
		.NPC(NPC)
	);

	initial begin
		// Initialize Inputs
		PC = 32'h3000;
		RD = 32'h3100;
		imm16 = 0;
		imm26 = 0;
		NPC_Sel = 0;
		zero = 0;

		// Wait 100 ns for global reset to finish
		#100;
		imm16 = 16'h23;
		NPC_Sel = 3'b001;
		#20;
		zero = 1'b1;
		#20;
		imm26 = 26'h3082;
		NPC_Sel = 3'b010;
		#20;
		
        
		NPC_Sel = 3'b011;
		#20;
		// Add stimulus here

	end
      
endmodule

