`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    09:14:49 11/23/2026 
// Design Name: 
// Module Name:    LWDR 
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
module LWDR(
    input [31:0] memword,
    input [4:0] rt,
    output [4:0] LWDRRegAddr
    );

    wire [4:0] temp = rt + memword[4:0];
    assign LWDRRegAddr = {{1'b1}, temp[3:0]};

endmodule
