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
    output reg [31:0] Insn,
    output reg AdELIM
    );

    reg [31:0] ROM [0:4095];
    
    wire [31:0] ROM_addr;
    
initial begin
    $readmemh("code.txt", ROM, 0, 4095);
end

assign ROM_addr = ((Addr - 32'h00003000) >> 2);

always @(*) begin
    AdELIM = 1'b0;
    if (Addr[1:0] != 2'b00 | Addr > 32'h0000_6ffc | Addr < 32'h0000_3000) begin
        AdELIM = 1'b1;
        Insn = 32'h0;
    end
    else begin
        Insn = ROM[ROM_addr];
    end
end

endmodule
