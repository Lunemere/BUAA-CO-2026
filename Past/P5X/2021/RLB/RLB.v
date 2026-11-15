`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    03:30:22 11/14/2026 
// Design Name: 
// Module Name:    RLB 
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
module RLB(
    input [5:0] OpCode,
    input [31:0] RD1,
    input [31:0] RD2,
	 input [15:0] imm16,
    output IsRLB,
    output RI,
    output reg [31:0] RLBResult
    );
	 
	 reg [31:0] mask;
	 reg [31:0] low;
	 
	 assign IsRLB = (OpCode == 6'h3f);
	 assign RI = (imm16 > 31);
	 
	 
	 always @(*) begin
		 mask = 32'hffff_ffff;
		 if (imm16 == 0) begin
			 RLBResult = RD1;
		 end
		 else begin
			 mask = mask >> (6'h20 - imm16);
			 low = mask & (~RD1);
			 mask = ~mask;
			 RLBResult = (mask & RD1);
			 RLBResult = RLBResult | low;
		 end
	 end

endmodule
