`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    07:08:14 11/03/2026 
// Design Name: 
// Module Name:    IM 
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
module IM(
    input [31:0] Addr,
    output [31:0] Insn
    );

	 reg [31:0] ROM [0:4095];
	 
	 wire [31:0] ROM_addr;
	 
initial begin
	 $readmemh("code.txt", ROM, 0, 4095);
end

assign ROM_addr = ((Addr - 32'h00003000) >> 2);

assign Insn = ROM[ROM_addr];

endmodule
 