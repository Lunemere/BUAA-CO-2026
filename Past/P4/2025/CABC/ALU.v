`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    17:45:52 11/03/2026 
// Design Name: 
// Module Name:    ALU 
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
module ALU(
    input [31:0] operand1,
    input [31:0] operand2,
    input [3:0] type,
    output [31:0] result,
    output zero,
	 output equal
    );
	 
	 parameter or_type = 4'b0001,
				  beq_type = 4'b0010,
				  lui_type = 4'b0011,
				  sw_type = 4'b0100,
				  lw_type = 4'b0101,
				  sub_type = 4'b0110,
				  add_type = 4'b0111,
				  j_type = 4'b1001,
				  and_type = 4'b1010,
				  jal_type = 4'b1011,
				  jr_type = 4'b1100,
				  cabc_type = 4'b1101;
				  
	 wire [31:0] add_result = operand1 + operand2;
	 wire [31:0] sub_result = operand1 - operand2;
	 wire [31:0] or_result = operand1 | operand2;
	 wire [31:0] lui_result = operand2 << 8'h10;
	 wire [31:0] and_result = operand1 & operand2;
	 wire [31:0] xor_result;
	 
	 cabc cabc (
		 .operand1(operand1), 
		 .operand2(operand2), 
		 .xor_result(xor_result), 
		 .equal(equal)
		 );
	 
	 assign result = (type == or_type) ? or_result :
						  (type == lui_type) ? lui_result :
						  (type == sw_type) ? add_result :
						  (type == lw_type) ? add_result :
						  (type == sub_type) ? sub_result :
						  (type == add_type) ? add_result :
						  (type == and_type) ? and_result : 
						  (type == cabc_type) ? xor_result : 32'h0;
						  
	 assign zero = sub_result == 32'h0000_0000;
				  


endmodule
