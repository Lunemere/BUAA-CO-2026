`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    07:40:30 11/22/2026 
// Design Name: 
// Module Name:    JTL 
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
module JTL(
    input [31:0] Rs,
    input [31:0] Rt,
    input [31:0] B,
    output [31:0] target
    );

    wire [31:0] A = Rs + Rt;

    assign target = (A < B) ? A : B;


endmodule
