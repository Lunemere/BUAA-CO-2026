`timescale 1ns / 1ps
`include "Defines.vh"

module DM(
    input [31:0] ReadAddr,
    input [31:0] WriteAddr,
    input [31:0] WD,
    input [31:0] PC,
    input WE,
    input [2:0] MemSize,
    input LoadUnsigned,
    input clk,
    input reset,
    output reg [31:0] Data
);
    reg [31:0] RAM [0:3071]; // 12 KiB as required by the spec
    wire [31:0] RAM_addr = WriteAddr >> 2;
    wire [31:0] ReadWord = RAM[ReadAddr >> 2];
    wire [31:0] Word = RAM[RAM_addr];
    wire [4:0] Shift = {WriteAddr[1:0], 3'b000};
    wire [31:0] Shifted = ReadWord >> {ReadAddr[1:0], 3'b000};
    reg [31:0] WriteWord;
    integer i;

    // The little-endian byte/halfword paths are already wired up; adding lb/lh/sb/sh only needs decoding.
    // The spec guarantees valid addresses and alignment; no exception or out-of-range address wrapping is implemented here.
    always @(*) begin
        Data = ReadWord;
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
            $display("%d@%h: *%h <= %h", $time, PC, {WriteAddr[31:2], 2'b00}, WriteWord);
        end
    end
endmodule
