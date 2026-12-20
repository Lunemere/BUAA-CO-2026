`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   23:55:51 11/03/2026
// Design Name:   PC
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: PC
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench;

	// Inputs
	reg clk;
	reg reset;
	reg [31:0] NPC;

	// Outputs
	wire [31:0] PC;

	// Instantiate the Unit Under Test (UUT)
	PC uut (
		.clk(clk), 
		.reset(reset), 
		.NPC(NPC), 
		.PC(PC)
	);

	initial begin
		// Initialize Inputs
		clk = 0;
		reset = 0;
		NPC = 0;

		// Wait 100 ns for global reset to finish
		reset = 1;
		#100;
		reset = 0;
		NPC = 32'h1b;
		#20;
		NPC = 32'hb9;
		#20;
        
		// Add stimulus here
	end
	
	always #10 clk = ~clk;
      
endmodule

