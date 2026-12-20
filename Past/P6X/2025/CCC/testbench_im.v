`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   00:27:06 11/04/2026
// Design Name:   IM
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench_im.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: IM
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_im;

	// Inputs
	reg [31:0] Addr;

	// Outputs
	wire [31:0] Insn;

	// Instantiate the Unit Under Test (UUT)
	IM uut (
		.Addr(Addr), 
		.Insn(Insn)
	);

	initial begin
		// Initialize Inputs
		Addr = 0;

		// Wait 100 ns for global reset to finish
		#100;
		Addr = 32'h00003004;
		#20;
        
		// Add stimulus here

	end
      
endmodule

