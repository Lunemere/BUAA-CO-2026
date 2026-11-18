`timescale 1ns / 1ps
`include "Defines.vh"

module DM(
    input [31:0] Addr,
    input [31:0] WD,
    input [31:0] PC,
    input WE,
    input [1:0] MemSize,
    input LoadUnsigned,
    input clk,
    input reset,
    output reg [31:0] Data
);
    reg [31:0] RAM [0:3071]; // 指导书要求 12 KiB
    wire [31:0] RAM_addr = Addr >> 2;
    wire [31:0] Word = RAM[RAM_addr];
    wire [4:0] Shift = {Addr[1:0], 3'b000};
    wire [31:0] Shifted = Word >> Shift;
    reg [31:0] WriteWord;
    integer i;

    // 小端字节/半字通路已经接好，新增 lb/lh/sb/sh 只需译码。
    // 指导书保证有效地址与对齐；这里不实现异常或越界地址取模。
    always @(*) begin
        Data = Word;
        WriteWord = WD;
        case (MemSize)
            `MEM_BYTE: begin
                Data = LoadUnsigned ? {24'd0, Shifted[7:0]} :
                                      {{24{Shifted[7]}}, Shifted[7:0]};
                WriteWord = (Word & ~(32'hff << Shift)) |
                            ((WD & 32'hff) << Shift);
            end
            `MEM_HALF: begin
                Data = LoadUnsigned ? {16'd0, Shifted[15:0]} :
                                      {{16{Shifted[15]}}, Shifted[15:0]};
                WriteWord = (Word & ~(32'hffff << Shift)) |
                            ((WD & 32'hffff) << Shift);
            end
            default: begin end
        endcase
    end

    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 3072; i = i + 1) RAM[i] <= 32'd0;
        end
        else if (WE) begin
            RAM[RAM_addr] <= WriteWord;
            $display("%d@%h: *%h <= %h", $time, PC, {Addr[31:2], 2'b00}, WriteWord);
        end
    end
endmodule
