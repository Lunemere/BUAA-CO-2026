`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   00:43:51 11/04/2026
// Design Name:   GRF
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench_grf.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: GRF
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_grf;

	// Inputs
	reg [4:0] A1;
	reg [4:0] A2;
	reg [4:0] A3;
	reg [31:0] WD;
	reg clk;
	reg reset;
	reg WE;

	// Outputs
	wire [31:0] RD1;
	wire [31:0] RD2;

	// Instantiate the Unit Under Test (UUT)
	GRF uut (
		.A1(A1), 
		.A2(A2), 
		.A3(A3), 
		.WD(WD), 
		.clk(clk), 
		.reset(reset), 
		.WE(WE), 
		.RD1(RD1), 
		.RD2(RD2)
	);

	initial begin
		// Initialize Inputs
		A1 = 0;
		A2 = 0;
		A3 = 0;
		WD = 0;
		clk = 0;
		reset = 0;
		WE = 0;

		// Wait 100 ns for global reset to finish
		reset = 1;
		WE = 1;
		#100;
		reset = 0;
		A3 = 5'b00100;
		WD = 32'h46;
		#40;
		A1 = 5'b00100;
		A2 = 5'b00101;
		A3 = 5'b00101;
		WD = 32'ha5;
		
        
		// Add stimulus here

	end
	always #20 clk = ~clk;
      
endmodule

