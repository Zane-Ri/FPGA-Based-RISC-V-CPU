`timescale 1ns/1ps
`default_nettype none

package rv32_pkg;

  // ALU ops
  typedef enum logic [3:0] {
    ALU_ADD  = 4'd0,
    ALU_SUB  = 4'd1,
    ALU_AND  = 4'd2,
    ALU_OR   = 4'd3,
    ALU_XOR  = 4'd4,
    ALU_SLL  = 4'd5,
    ALU_SRL  = 4'd6,
    ALU_SRA  = 4'd7,
    ALU_SLT  = 4'd8,
    ALU_SLTU = 4'd9
  } alu_op_t;

  // Branch types
  typedef enum logic [2:0] {
    BR_NONE = 3'd0,
    BR_BEQ  = 3'd1,
    BR_BNE  = 3'd2,
    BR_BLT  = 3'd3,
    BR_BGE  = 3'd4,
    BR_BLTU = 3'd5,
    BR_BGEU = 3'd6
  } branch_t;

  // Writeback select
  typedef enum logic [1:0] {
    WB_ALU = 2'd0,
    WB_MEM = 2'd1,
    WB_PC4 = 2'd2
  } wb_sel_t;

  // Main control bundle
  typedef struct packed {
    logic      reg_write;
    logic      mem_read;
    logic      mem_write;
    logic [2:0] mem_funct3;     // size/sign for loads; size for stores
    alu_op_t   alu_op;
    logic      alu_src_imm;     // B operand is imm (else rs2)
    logic      alu_src_pc;      // A operand is PC (else rs1)
    branch_t   branch;
    logic      jump;            // JAL
    logic      jump_reg;        // JALR
    wb_sel_t   wb_sel;          // ALU/MEM/PC+4
    logic      uses_rs1;
    logic      uses_rs2;
  } ctrl_t;

  // Immediate generators
  function automatic logic [31:0] imm_i(input logic [31:0] ins);
    imm_i = {{20{ins[31]}}, ins[31:20]};
  endfunction

  function automatic logic [31:0] imm_s(input logic [31:0] ins);
    imm_s = {{20{ins[31]}}, ins[31:25], ins[11:7]};
  endfunction

  function automatic logic [31:0] imm_b(input logic [31:0] ins);
    imm_b = {{19{ins[31]}}, ins[31], ins[7], ins[30:25], ins[11:8], 1'b0};
  endfunction

  function automatic logic [31:0] imm_u(input logic [31:0] ins);
    imm_u = {ins[31:12], 12'b0};
  endfunction

  function automatic logic [31:0] imm_j(input logic [31:0] ins);
    imm_j = {{11{ins[31]}}, ins[31], ins[19:12], ins[20], ins[30:21], 1'b0};
  endfunction

endpackage

`default_nettype wire
