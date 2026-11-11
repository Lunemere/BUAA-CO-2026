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
    output reg [31:0] Data,
	output reg AdELDM,
	output reg AdESDM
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
			if (WE && ~AdELDM) begin
				RAM[RAM_addr] <= WD;
			end
		end
	end

	always @(*) begin
		AdELDM = 1'b0;
		AdESDM = 1'b0;
		if (Addr[1:0] != 2'b00 | Addr > 32'h2fff) begin
			AdELDM = 1'b1;
			Data = 32'h0;
		end
		else begin
			Data = RAM[RAM_addr];
		end

		if (Addr[1:0] != 2'b00 | Addr > 32'h2fff) begin
			AdESDM = 1'b1;
		end
	end

endmodule
