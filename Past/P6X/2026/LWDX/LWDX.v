`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    08:40:50 11/22/2026 
// Design Name: 
// Module Name:    LWDX 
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
module LWDX(
    input [4:0] vaddr,
    input [4:0] memword,
    input [4:0] idx,
    output [4:0] target
    );

    wire [4:0] temp1 = vaddr ^ memword;
    wire [4:0] temp2 = temp1 & 5'b11110;
    assign target = temp2 + idx;


endmodule
