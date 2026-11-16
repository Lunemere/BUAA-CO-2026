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
    input [31:0] AddResult, // the result of add
    input [1:0] ErrorType,  // store the source of the exception
    output [31:0] EPCOut,   // the value of EPC
    output [31:0] CP0Out,    // the value read from epc
    output Req               // indicate whether the error happens
    );

    localparam  SrSign = 5'b01100,
                CauseSign = 5'b01101,
                EpcSign = 5'b01110,
                BvaSign = 5'b01000;

    reg [31:0] SR;
    reg [31:0] CAUSE;
    reg [31:0] EPC;
    reg [31:0] BadVAddr;

    initial begin
        SR <= 32'b0;
        CAUSE <= 32'b0;
        EPC <= 32'b0;
        BadVAddr <= 32'b0;
    end

    wire [31:0] SrMask = 32'h2;
    wire [31:0] CauseMask = 32'h7c;

    always @(posedge clk) begin
        if (reset) begin
            SR <= 32'b0;
            CAUSE <= 32'b0;
            EPC <= 32'b0;
            BadVAddr <= 32'b0;
        end
        else begin
            if (en) begin
                case (CP0Addr)
                    SrSign: begin
                        SR <= CP0In & SrMask;
                    end
                    CauseSign: begin
                        CAUSE <= CP0In & CauseMask;
                    end
                    EpcSign: begin
                        EPC <= CP0In;
                    end
                endcase
            end

            if (EXLClr) begin
                SR[1] <= 1'b0;  // clear the exception status
            end

            if (ExcCodeIn != 5'b00000 && SR[1] == 0 && Req) begin // has the exception and no abnormalities at this moment
                CAUSE[6:2] <= ExcCodeIn;        // record the exception type
                EPC <= VPC;
                SR[1] <= 1'b1;
            end

            if (Req) begin
                if (ErrorType == 2'b00) begin
                    BadVAddr <= VPC;
                end
                else if (ErrorType == 2'b01) begin
                    BadVAddr <= AddResult;
                end
                else if (ErrorType == 2'b10) begin
                    BadVAddr <= AddResult;
                end
                else begin
                    BadVAddr <= BadVAddr;
                end
            end
            else begin
                BadVAddr <= BadVAddr;
            end
        end
    end

    assign EPCOut = EPC;
    assign CP0Out = (CP0Addr == BvaSign) ? BadVAddr :
                    (CP0Addr == SrSign) ? SR :
                    (CP0Addr == CauseSign) ? CAUSE :
                    (CP0Addr == EpcSign) ? EPC : 32'b0;
    assign Req = (ExcCodeIn != 5'h0 && !SR[1]);     // only response when SR[1] equal zero

endmodule
