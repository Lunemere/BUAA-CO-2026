`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    18:50:36 11/04/2026 
// Design Name: 
// Module Name:    eam 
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
module eam(
    input [31:0] operand1,
    input [31:0] operand2,
    output [31:0] eam_result
    );

	 wire [15:0] tmp;
	 
	 assign tmp = ($signed(operand1[15:0]) % 17 + 17) % 17;
	 
	 assign eam_result = (operand2[31]) ? {{16{1'b1}}, tmp} : {{16{1'b0}}, tmp};

endmodule
