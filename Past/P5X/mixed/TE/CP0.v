`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    23:48:55 11/10/2026 
// Design Name: 
// Module Name:    CP0 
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
module CP0(
    input clk,
    input reset,
    input en,   // write enable
    input [4:0] CP0Addr,    // write addr
    input [31:0] CP0In,     // write data
    input [31:0] VPC,       // exception PC
    input [4:0] ExcCodeIn,  // error type
    input EXLClr,           // clear the EXL
    output [31:0] EPCOut,   // the value of EPC
    output [31:0] CP0Out,    // the value read from epc
    output reg [1:0] depth,
    output Req               // indicate whether the error happens
    );

    localparam  SrSign = 5'b01100,
                CauseSign = 5'b01101,
                EpcSign = 5'b01110;

    wire [31:0] SR;
    reg [31:0] CAUSE;
    reg [31:0] EPC;
    reg [31:0] EPCSave;
    reg [31:0] CauseSave;

    initial begin
        depth <= 2'b00;
        EPCSave <= 32'b0;
        CauseSave <= 32'b0;
        CAUSE <= 32'b0;
        EPC <= 32'b0;
    end

    assign SR = (depth != 2'b00) ? 32'h2 : 32'h0;
    wire [31:0] CauseMask = 32'h7c;

    always @(posedge clk) begin
        if (reset) begin
            depth <= 2'b00;
            CAUSE <= 32'b0;
            EPC <= 32'b0;
            EPCSave <= 32'b0;
            CauseSave <= 32'b0;
        end
        else begin
            if (Req) begin
                if (depth < 2'b10) begin
                    if (depth == 2'b01) begin
                        EPCSave <= EPC;
                        CauseSave <= CAUSE;
                    end
                    CAUSE[6:2] <= ExcCodeIn;
                    EPC <= VPC;
                    depth <= depth + 2'b01;
                end
            end
            else if (EXLClr) begin
                if (depth == 2'b10) begin
                    EPC <= EPCSave;
                    CAUSE <= CauseSave;
                    depth <= 2'b01;
                end
                else if (depth == 2'b01) begin
                    depth <= 2'b00;
                end
            end
            else if (en) begin
                case (CP0Addr)
                    CauseSign: begin
                        CAUSE <= CP0In & CauseMask;
                    end
                    EpcSign: begin
                        EPC <= CP0In;
                    end
                endcase
            end
        end
    end

    assign EPCOut = EPC;
    assign CP0Out = (CP0Addr == SrSign) ? SR :
                    (CP0Addr == CauseSign) ? CAUSE :
                    (CP0Addr == EpcSign) ? EPC : 32'b0;
    assign Req = (ExcCodeIn != 5'h0);

endmodule
