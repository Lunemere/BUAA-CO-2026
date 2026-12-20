`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:
//
// Create Date:    02:01:46 11/23/2026 
// Design Name: 
// Module Name:    LHP 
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
module LHP(
    input [31:0] Rt,
    input [31:0] memword,
    output reg [4:0] LHPRegAddr
    );

    wire [31:0] temp = Rt ^ memword;
    reg [5:0] highest;

    always @(*) begin
        if (temp[31:16] == temp[15:0]) begin
            for (highest = 6'd31; temp[highest] == 1'b0 && $signed(highest) > 6'd0; highest = highest - 6'd1) begin
                
            end
            LHPRegAddr = highest[4:0]; // Return the index of the highest set bit in the XOR result.
        end
        else begin
            LHPRegAddr = 5'd31; // If the upper and lower halves are not equal, return 31 (indicating no valid highest bit).
        end
    end

endmodule
