`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    08:56:33 11/23/2026 
// Design Name: 
// Module Name:    ASBJ 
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
module ASBJ(
    input [31:0] RD1,
    input [31:0] Instr,
    output reg [31:0] ASBJResult,
    output reg En
    );

    wire [4:0] shamt = Instr[4:0];
    wire [31:0] limit = {{16{Instr[15]}}, Instr[15:0]};
    wire [31:0] shifted = $signed(RD1) >>> shamt;

    always @(*) begin
        if ($signed(shifted) < $signed(limit)) begin
            En = 1'b1;
            ASBJResult = shifted;
        end else if ($signed(shifted) > $signed(limit)) begin
            En = 1'b1;
            ASBJResult = RD1 << shamt;
        end
        else begin
            En = 1'b0;
            ASBJResult = 32'd0;
        end
    end


endmodule
