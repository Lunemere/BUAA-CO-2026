`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    01:29:38 11/23/2026 
// Design Name: 
// Module Name:    DSC 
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
module DSC(
    input [31:0] Rt,
    input [15:0] imm16,
    output [31:0] DSCResult
    );

    wire [4:0] left_shift = imm16[15:11];
    wire [4:0] right_shift = imm16[4:0];

    wire [31:0] left_result = Rt << left_shift;
    wire [31:0] right_result = $signed(Rt) >>> right_shift;

    assign DSCResult = left_result ^ right_result;

endmodule
