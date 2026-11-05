`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   18:22:02 11/04/2026
// Design Name:   mips
// Module Name:   C:/study document/CO/Experiment/Past/P4/2025/lhboc/testbench_mips.v
// Project Name:  lhboc
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: mips
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_mips;

	// Inputs
	reg clk;
	reg reset;

	// Instantiate the Unit Under Test (UUT)
	mips uut (
		.clk(clk), 
		.reset(reset)
	);

	initial begin
		// Initialize Inputs
		clk = 0;
		reset = 0;

		// Wait 100 ns for global reset to finish
		reset = 1;
		#100;
		reset = 0;
		
		#200;
        
		// Add stimulus here

	end
	always #10 clk = ~clk;
      
endmodule

