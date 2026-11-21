`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    23:31:57 11/20/2026 
// Design Name: 
// Module Name:    LBGET 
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
module LBGET(
    input [7:0] memword,
    input [4:0] base,
    input [4:0] rt,
    output [31:0] LBGETResult,
    output [4:0] LBGETRegAddr
    );

    wire Condition = (memword[7] == 1'b0);

    assign LBGETResult = {{24{memword[7]}}, memword};
    assign LBGETRegAddr = Condition ? rt : base;

endmodule
