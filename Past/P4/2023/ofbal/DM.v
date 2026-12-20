`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    18:16:21 11/03/2026 
// Design Name: 
// Module Name:    DM 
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
module DM(
    input [31:0] Addr,
    input [31:0] WD,
    input WE,
    input clk,
    input reset,
    output [31:0] Data
    );
	 
	 reg [31:0] RAM [0:4095];
	 
	 wire [31:0] RAM_addr;
	 
	 integer i;
	 
	 assign RAM_addr = (Addr >> 2);
	 
	 always @(posedge clk) begin
		 if (reset) begin
			 for (i = 0; i < 4096; i = i + 1) begin
				 RAM[i] <= 32'h0;
			 end
		 end
		 else begin
			 if (WE) begin
				 RAM[RAM_addr] <= WD;
			 end
		 end
	end
	
	assign Data = RAM[RAM_addr];


endmodule
