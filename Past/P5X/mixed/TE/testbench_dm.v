`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   00:53:06 11/04/2026
// Design Name:   DM
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench_dm.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: DM
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_dm;

	// Inputs
	reg [31:0] Addr;
	reg [31:0] WD;
	reg WE;
	reg clk;
	reg reset;

	// Outputs
	wire [31:0] Data;

	// Instantiate the Unit Under Test (UUT)
	DM uut (
		.Addr(Addr), 
		.WD(WD), 
		.WE(WE), 
		.clk(clk), 
		.reset(reset), 
		.Data(Data)
	);

	initial begin
		// Initialize Inputs
		Addr = 0;
		WD = 0;
		WE = 0;
		clk = 0;
		reset = 0;

		// Wait 100 ns for global reset to finish
		reset = 1'b1;
		#100;
		Addr = 32'h4;
		WD = 32'h49;
		WE = 1'b1;
		reset = 1'b0;
		#20;
        
		// Add stimulus here

	end
	always #10 clk = ~clk;
      
endmodule

