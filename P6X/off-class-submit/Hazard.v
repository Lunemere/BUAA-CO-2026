`timescale 1ns / 1ps
`include "Defines.vh"

// 这里只处理寄存器编号和时间，不出现任何具体指令名。
module Hazard(
    input [4:0] D_A1, D_A2,
    input [1:0] D_TuseRs, D_TuseRt,
    input [4:0] E_A1, E_A2, E_RegAddr, // E_A1 indicate the addr of rd1
    input [1:0] E_Tnew,
    input [4:0] M_A1, M_A2, M_RegAddr,
    input [1:0] M_Tnew,
    input [4:0] W_RegAddr,
    output Stall,
    output [1:0] D_FwdRs, D_FwdRt,
    output [1:0] E_FwdRs, E_FwdRt,
    output [1:0] M_FwdRs, M_FwdRt
);
    function NeedStall;
        input [4:0] source;
        input [1:0] use_time;
        input [4:0] e_addr, m_addr;
        input [1:0] e_time, m_time;
        begin
            // 只看最近的写入者，避免旧指令引发多余阻塞。
            if (source == 0 || use_time == `USE_NONE)
                NeedStall = 1'b0;
            else if (source == e_addr)
                NeedStall = use_time < e_time;
            else if (source == m_addr)
                NeedStall = use_time < m_time;
            else
                NeedStall = 1'b0;
        end
    endfunction

    function [1:0] Forward;
        input [4:0] source, e_addr, m_addr, w_addr;
        input [1:0] e_time, m_time;
        begin
            Forward = `FWD_ORIGINAL;
            if (source != 0) begin
                // 较新的值尚未就绪时，不能选较旧的同名值。
                if (source == e_addr)
                    Forward = (e_time == 0) ? `FWD_E : `FWD_ORIGINAL;
                else if (source == m_addr)
                    Forward = (m_time == 0) ? `FWD_M : `FWD_ORIGINAL;
                else if (source == w_addr)
                    Forward = `FWD_W;
            end
        end
    endfunction

    assign Stall = NeedStall(D_A1, D_TuseRs, E_RegAddr, M_RegAddr, E_Tnew, M_Tnew) |
                   NeedStall(D_A2, D_TuseRt, E_RegAddr, M_RegAddr, E_Tnew, M_Tnew); // judge when the rs or rt will be used
    assign D_FwdRs = Forward(D_A1, E_RegAddr, M_RegAddr, W_RegAddr, E_Tnew, M_Tnew);
    assign D_FwdRt = Forward(D_A2, E_RegAddr, M_RegAddr, W_RegAddr, E_Tnew, M_Tnew);
    assign E_FwdRs = Forward(E_A1, 5'd0, M_RegAddr, W_RegAddr, 2'd0, M_Tnew);
    assign E_FwdRt = Forward(E_A2, 5'd0, M_RegAddr, W_RegAddr, 2'd0, M_Tnew);
    assign M_FwdRs = Forward(M_A1, 5'd0, 5'd0, W_RegAddr, 2'd0, 2'd0);
    assign M_FwdRt = Forward(M_A2, 5'd0, 5'd0, W_RegAddr, 2'd0, 2'd0);
endmodule
