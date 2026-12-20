`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    07:18:29 11/07/2026 
// Design Name: 
// Module Name:    gray 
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
module gray(
    input [7:0] in,
    output [7:0] out
    );
	 
	 assign out[1:0] = (in[1:0] ^ (in[1:0] >> 1));
	 assign out[3:2] = (in[3:2] ^ (in[3:2] >> 1));
	 assign out[5:4] = (in[5:4] ^ (in[5:4] >> 1));
	 assign out[7:6] = (in[7:6] ^ (in[7:6] >> 1));


endmodule
