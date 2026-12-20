`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    03:45:37 11/06/2026 
// Design Name: 
// Module Name:    swmm 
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
module swmm(
    input [31:0] result,
    input [31:0] RD2,
    output [31:0] addr
    );
	 
	 assign addr = (RD2[0] == 0) ? {result[31:2], {2{1'b0}}} : {result[29:0], {2{1'b0}}};

endmodule
