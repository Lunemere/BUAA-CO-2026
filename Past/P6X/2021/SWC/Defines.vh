`ifndef P6X_DEFINES_VH
`define P6X_DEFINES_VH

// Operation names are kept separate from instruction names: several instructions can share one operation.
`define ALU_ADD  4'd0
`define ALU_SUB  4'd1
`define ALU_OR   4'd2
`define ALU_AND  4'd3
`define ALU_XOR  4'd4
`define ALU_NOR  4'd5
`define ALU_SLT  4'd6
`define ALU_SLTU 4'd7
`define ALU_SLL  4'd8
`define ALU_SRL  4'd9
`define ALU_SRA  4'd10
`define ALU_SWC  4'd11

`define A_RS    2'd0
`define A_SHAMT 2'd1
`define A_PC    2'd2
`define A_ZERO  2'd3

`define RESULT_ALU   2'd0
`define RESULT_MEM   2'd1
`define RESULT_EARLY 2'd2

`define NPC_SEQ    2'd0
`define NPC_BRANCH 2'd1
`define NPC_IMM    2'd2
`define NPC_REG    2'd3

`define CMP_EQ     3'd0
`define CMP_NE     3'd1
`define CMP_LTZ    3'd2
`define CMP_LEZ    3'd3
`define CMP_GTZ    3'd4
`define CMP_GEZ    3'd5
`define CMP_ALWAYS 3'd6

`define MEM_WORD 2'd0
`define MEM_HALF 2'd1
`define MEM_BYTE 2'd2

// Tuse: counting from the D stage, how many more cycles until the operand must be used.
`define USE_D    2'd0
`define USE_E    2'd1
`define USE_M    2'd2
`define USE_NONE 2'd3

`define FWD_ORIGINAL 2'd0
`define FWD_W        2'd1
`define FWD_M        2'd2
`define FWD_E        2'd3

`endif
