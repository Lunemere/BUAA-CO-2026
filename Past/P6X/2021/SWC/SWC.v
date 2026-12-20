`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    05:48:42 11/19/2026 
// Design Name: 
// Module Name:    SWC 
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
module SWC(
    input [31:0] RD1,
    input [31:0] RD2,
    output reg [31:0] Result,
    output Write
    );

    wire [4:0] n = RD2[4:0];
    reg count;
    reg [63:0] temp;
    integer i;
    integer j;

    always @(*) begin
        i = 0;
        count = 0;
        temp = {2{RD1}};
        for (j = 0; j < 32; j = j + 1) begin
            if (RD2[j] == 0) begin
                count = count ^ 1;
            end
        end

        if (n == 0) begin
            Result = RD1;
        end
        else if (count != 0) begin
            temp = temp << n;
            Result = temp[63:32];
        end
        else begin
            temp = temp >> n;
            Result = temp[31:0];
        end
    end

    assign Write = (RD2 != 0);

endmodule
