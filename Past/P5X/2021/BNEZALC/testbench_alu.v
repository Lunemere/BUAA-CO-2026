`timescale 1ns / 1ps

////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:   01:02:02 11/04/2026
// Design Name:   ALU
// Module Name:   C:/study document/CO/Experiment/P4/off-class/testbench_alu.v
// Project Name:  off-class
// Target Device:  
// Tool versions:  
// Description: 
//
// Verilog Test Fixture created by ISE for module: ALU
//
// Dependencies:
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
////////////////////////////////////////////////////////////////////////////////

module testbench_alu;

	// Inputs
	reg [31:0] operand1;
	reg [31:0] operand2;
	reg [5:0] type;
	reg zero;

	// Outputs
	wire [31:0] result;

	// Instantiate the Unit Under Test (UUT)
	ALU uut (
		.operand1(operand1), 
		.operand2(operand2), 
		.type(type), 
		.result(result), 
		.zero(zero)
	);

	initial begin
		// Initialize Inputs
		operand1 = 0;
		operand2 = 0;
		type = 0;
		zero = 0;

		// Wait 100 ns for global reset to finish
		#100;
		operand1 = 32'h0000_0808;
		operand2 = 32'h0000_0088;
		#20;
		type = 6'b000001;
		#20;
		type = 6'b000011;
		#20;
		type = 6'b000100;
		#20;
		type = 6'b000101;
        
		// Add stimulus here

	end
      
endmodule

