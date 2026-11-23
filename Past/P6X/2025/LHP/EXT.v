`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    17:41:36 11/03/2026 
// Design Name: 
// Module Name:    EXT 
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
module EXT(
    input [15:0] imm16,
    input EXTOp,
    output [31:0] imm32
    );
	 
	 parameter sign = 1'b1,
				  zero = 1'b0;
				  
	 wire [31:0] zero_ext;
	 wire [31:0] sign_ext;
	 
	 assign zero_ext = {{16{1'b0}}, imm16};
	 assign sign_ext = {{16{imm16[15]}}, imm16};
	 
	 assign imm32 = (EXTOp == sign) ? sign_ext :
												 zero_ext;

endmodule
