`timescale 1ns / 1ps
module tb_regression;
    reg clk = 0;
    reg reset = 1;
    mips uut(.clk(clk), .reset(reset));
    integer cycles = 0;
    integer limit = 20000;
    integer reset_kind = 0;
    integer reset_done = 1;
    integer i;
    reg [31:0] end_pc;
    reg was_reset = 1;
    always #5 clk = ~clk;

    initial begin
        if (!$value$plusargs("end_pc=%h", end_pc)) begin
            $display("FAIL missing end_pc");
            $finish;
        end
        if ($value$plusargs("limit=%d", limit)) begin end
        if ($value$plusargs("reset_kind=%d", reset_kind)) begin end
        reset_done = (reset_kind == 0);
        repeat (2) @(negedge clk);
        reset = 0;
        if (reset_kind != 0) begin
            @(negedge clk);
            while (!((reset_kind == 1 && uut.Stall) ||
                     (reset_kind == 2 && uut.M_MemWr && uut.W_WE))) @(negedge clk);
            reset = 1;
            repeat (2) @(negedge clk);
            reset = 0;
            reset_done = 1;
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            was_reset = 1;
            cycles = 0;
            #1;
            if (uut.F_PC !== 32'h3000 ||
                {uut.D_Valid, uut.E_Valid, uut.M_Valid, uut.W_Valid} !== 4'd0) begin
                $display("FAIL pipeline reset");
                $finish;
            end
            for (i = 0; i < 32; i = i + 1) begin
                if (uut.GRF.GRF[i] !== 0) begin
                    $display("FAIL GRF reset %d", i);
                    $finish;
                end
            end
            for (i = 0; i < 3072; i = i + 1) begin
                if (uut.DM.RAM[i] !== 0) begin
                    $display("FAIL DM reset %d", i);
                    $finish;
                end
            end
        end
        else begin
            if (was_reset) begin
                $display("EPOCH");
                was_reset = 0;
            end
            cycles = cycles + 1;
            if (uut.Stall) $display("STALL %08h", uut.D_PC);
            if (uut.W_Valid) $display("RETIRE %08h %08h", uut.W_PC, uut.W_Instr);
            if (uut.W_Valid && uut.W_PC == end_pc && reset_done) begin
                #1;
                for (i = 0; i < 32; i = i + 1)
                    $display("REG %0d %08h", i, uut.GRF.GRF[i]);
                for (i = 0; i < 3072; i = i + 1)
                    if (uut.DM.RAM[i] !== 0) $display("MEM %0d %08h", i, uut.DM.RAM[i]);
                $display("DONE %0d", cycles);
                $finish;
            end
            if (cycles > limit) begin
                $display("FAIL timeout");
                $finish;
            end
        end
    end
    initial begin
        #10000000;
        $display("FAIL watchdog");
        $finish;
    end
endmodule
