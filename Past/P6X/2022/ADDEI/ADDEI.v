`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    02:26:53 11/20/2026 
// Design Name: 
// Module Name:    ADDEI 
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
module ADDEI(
    input [31:0] RD1,
    input [15:0] offset,
    output [31:0] ADDEIResult
    );

    wire [32:0] temp1 = {{17{1'b1}}, offset};
    wire [32:0] temp2 = {{RD1[31]}, RD1};
    wire [32:0] temp = temp1 + temp2;

    assign ADDEIResult = (temp[32] != temp[31]) ? temp1[31:0] : temp[31:0];

endmodule
