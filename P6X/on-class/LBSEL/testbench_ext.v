`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   00:48:24 11/04/2026
// Design Name:   EXT
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench_ext.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: EXT
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_ext;

	// Inputs
	reg [15:0] imm16;
	reg EXTOp;

	// Outputs
	wire [31:0] imm32;

	// Instantiate the Unit Under Test (UUT)
	EXT uut (
		.imm16(imm16), 
		.EXTOp(EXTOp), 
		.imm32(imm32)
	);

	initial begin
		// Initialize Inputs
		imm16 = 0;
		EXTOp = 1'b0;

		// Wait 100 ns for global reset to finish
		#100;
		imm16 = 16'b1111_1111_1111_1111;
		#20;
		EXTOp = 1'b1;
        
		// Add stimulus here

	end
      
endmodule

