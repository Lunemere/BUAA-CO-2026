`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    07:10:35 11/22/2026 
// Design Name: 
// Module Name:    BMOAL 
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
module BMOAL(
    input [31:0] RD1,
    output Condition
    );
	
	integer i;
	integer count;

    always @(*) begin
        count = 0;
        for (i = 0; i < 32; i = i + 1) begin
            if (RD1[i] == 1'b1) begin
                count = count + 1;
            end
        end
    end

    assign Condition = (count > 16);

endmodule
