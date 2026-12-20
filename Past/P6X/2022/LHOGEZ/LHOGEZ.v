`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    09:43:14 11/20/2026 
// Design Name: 
// Module Name:    LHOGEZ 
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
module LHOGEZ(
    input [4:0] rt,
    input [15:0] memHalf,
    input [31:0] M_PC,
    output [4:0] M_LHOGEZRegAddr,
    output [31:0] M_LHOGEZData
    );

    integer countone;
    integer countzero;
    integer i;

    reg Condition;

    always @(*) begin
        countone = 0;
        countzero = 0;
        for (i = 0; i < 16; i = i + 1) begin
            if (memHalf[i] == 1'b1) begin
                countone = countone + 1;
            end else begin
                countzero = countzero + 1;
            end
        end
        Condition = (countone >= countzero) ? 1'b1 : 1'b0;
    end

    assign M_LHOGEZRegAddr = (Condition) ? rt : 5'd31;
    assign M_LHOGEZData = (Condition) ? {{16{memHalf[15]}}, memHalf} : M_PC + 32'd4;

endmodule
