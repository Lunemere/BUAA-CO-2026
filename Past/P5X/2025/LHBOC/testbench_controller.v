`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   00:56:25 11/04/2026
// Design Name:   Controller
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench_controller.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: Controller
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_controller;

	// Inputs
	reg [5:0] OpCode;
	reg [5:0] Funct;

	// Outputs
	wire [2:0] NPC_Sel;
	wire RFWr;
	wire [5:0] type;
	wire EXTOp;
	wire ALUSrc;
	wire RegDst;
	wire Mem2Reg;
	wire MemWr;
	wire Addr2Reg;

	// Instantiate the Unit Under Test (UUT)
	Controller uut (
		.OpCode(OpCode), 
		.Funct(Funct), 
		.NPC_Sel(NPC_Sel), 
		.RFWr(RFWr), 
		.type(type), 
		.EXTOp(EXTOp), 
		.ALUSrc(ALUSrc), 
		.RegDst(RegDst), 
		.Mem2Reg(Mem2Reg), 
		.MemWr(MemWr), 
		.Addr2Reg(Addr2Reg)
	);

	initial begin
		// Initialize Inputs
		OpCode = 0;
		Funct = 0;

		// Wait 100 ns for global reset to finish
		#100;
		OpCode = 6'h0c;
		#20;
		OpCode = 6'h23;
		#20;
		OpCode = 6'h0;
		Funct = 6'h20;
		#20;
		Funct = 6'h24;
        
		// Add stimulus here

	end
      
endmodule

