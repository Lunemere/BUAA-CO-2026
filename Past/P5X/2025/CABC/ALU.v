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
    input [5:0] type,
    output [31:0] result,
	output Overflow,
	output AdELALU,
	output AdESALU,
    output zero,
	output Equal
);
	
	parameter or_type = 6'b000001,
				beq_type = 6'b000010,
				lui_type = 6'b000011,
				sw_type = 6'b000100,
				lw_type = 6'b000101,
				sub_type = 6'b000110,
				add_type = 6'b000111,
				j_type = 6'b001001,
				and_type = 6'b001010,
				jal_type = 6'b001011,
				jr_type = 6'b001100,
				syscall_type = 6'b001101,
				mfc0_type = 6'b001110,
				mtc0_type = 6'b001111,
				eret_type = 6'b010000,
				nop_type = 6'b010001,
				cabc_type = 6'b010010;
	
	wire [32:0] add_temp = {operand1[31], operand1} + {operand2[31], operand2};
	wire [32:0] minus_temp = {operand1[31], operand1} - {operand2[31], operand2};
				
	wire [31:0] add_result = operand1 + operand2;
	wire [31:0] sub_result = operand1 - operand2;
	wire [31:0] or_result = operand1 | operand2;
	wire [31:0] lui_result = operand2 << 8'h10;
	wire [31:0] and_result = operand1 & operand2;
	wire [31:0] xor_result;

	CABC CABC (
    .RD1(operand1), 
    .RD2(operand2), 
    .Equal(Equal),
	.xor_result(xor_result)
    );
	
	assign result = (type == or_type) ? or_result :
						(type == lui_type) ? lui_result :
						(type == sw_type) ? add_result :
						(type == lw_type) ? add_result :
						(type == sub_type) ? sub_result :
						(type == add_type) ? add_result :
						(type == and_type) ? and_result :
						(type == cabc_type) ? xor_result : 32'h0;
	
	assign Overflow = (type == add_type) ? (add_temp[32] != add_temp[31]) :
					(type == sub_type) ? (minus_temp[32] != minus_temp[31]) : 1'b0;

	// Address overflow is qualified by IsLoad/IsStore in ExcUnit.
	assign AdELALU = (add_temp[32] != add_temp[31]);
	assign AdESALU = (add_temp[32] != add_temp[31]);

	assign zero = sub_result == 32'h0000_0000;
				


endmodule
