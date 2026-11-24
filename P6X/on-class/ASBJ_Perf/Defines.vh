`ifndef P6X_DEFINES_VH
`define P6X_DEFINES_VH

// Operation names are kept separate from instruction names: several instructions can share one operation.
`define ALU_ADD  5'd0
`define ALU_SUB  5'd1
`define ALU_OR   5'd2
`define ALU_AND  5'd3
`define ALU_XOR  5'd4
`define ALU_NOR  5'd5
`define ALU_SLT  5'd6
`define ALU_SLTU 5'd7
`define ALU_SLL  5'd8
`define ALU_SRL  5'd9
`define ALU_SRA  5'd10

`define A_RS    3'd0
`define A_SHAMT 3'd1
`define A_PC    3'd2
`define A_ZERO  3'd3

`define RESULT_ALU   3'd0
`define RESULT_MEM   3'd1
`define RESULT_EARLY 3'd2

`define NPC_SEQ    3'd0
`define NPC_BRANCH 3'd1
`define NPC_IMM    3'd2
`define NPC_REG    3'd3

// Delay-slot policy for the instruction in D.
`define SLOT_KEEP            3'd0
`define SLOT_CLEAR_IF_FALSE  3'd1
`define SLOT_CLEAR_IF_TRUE   3'd2
`define SLOT_CLEAR_ALWAYS    3'd3

`define CMP_EQ     4'd0
`define CMP_NE     4'd1
`define CMP_LTZ    4'd2
`define CMP_LEZ    4'd3
`define CMP_GTZ    4'd4
`define CMP_GEZ    4'd5
`define CMP_ALWAYS 4'd6

`define MEM_WORD 3'd0
`define MEM_HALF 3'd1
`define MEM_BYTE 3'd2

// Tuse: counting from the D stage, how many more cycles until the operand must be used.
`define USE_D    2'd0
`define USE_E    2'd1
`define USE_M    2'd2
`define USE_NONE 2'd3

`define FWD_ORIGINAL 2'd0
`define FWD_W        2'd1
`define FWD_M        2'd2
`define FWD_E        2'd3

// When the real destination register is known (exam hooks; see the add-instruction manual, section 10).
// FIXED: RegAddr from Controller (DExt may still override it in D).
// E: ALU decides via SetDest/WriteOK.  M: MExt decides via SetDest/WriteOK/SetData.
// Until it is known, Hazard treats every register in [LateLo, LateHi] as possibly written.
`define DEST_FIXED 2'd0
`define DEST_E     2'd1
`define DEST_M     2'd2

// Stage hooks: one number per custom instruction, 0 means unused.
`define DOP_NONE 3'd0
`define DOP_ASBJ 3'd1
`define MOP_NONE 3'd0

`endif
