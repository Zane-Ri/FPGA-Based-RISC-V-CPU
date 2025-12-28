`timescale 1ns/1ps
`default_nettype none

module rv32_decoder (
  input  logic [31:0] ins,
  output rv32_pkg::ctrl_t ctrl,
  output logic [31:0] imm,
  output logic [4:0]  rs1,
  output logic [4:0]  rs2,
  output logic [4:0]  rd
);
  import rv32_pkg::*;

  logic [6:0] opcode;
  logic [2:0] funct3;
  logic [6:0] funct7;

  assign opcode = ins[6:0];
  assign rd     = ins[11:7];
  assign funct3 = ins[14:12];
  assign rs1    = ins[19:15];
  assign rs2    = ins[24:20];
  assign funct7 = ins[31:25];

  always_comb begin
    ctrl = '0;
    imm  = 32'd0;

    unique case (opcode)

      7'b0110111: begin // LUI
        ctrl.reg_write  = 1'b1;
        ctrl.wb_sel     = WB_ALU;
        ctrl.alu_op     = ALU_ADD;
        ctrl.alu_src_imm= 1'b1;
        ctrl.alu_src_pc = 1'b0;   // A=rs1, but rs1 unused; core can force A=0 when uses_rs1=0
        ctrl.uses_rs1   = 1'b0;
        ctrl.uses_rs2   = 1'b0;
        imm             = imm_u(ins);
      end

      7'b0010111: begin // AUIPC
        ctrl.reg_write  = 1'b1;
        ctrl.wb_sel     = WB_ALU;
        ctrl.alu_op     = ALU_ADD;
        ctrl.alu_src_imm= 1'b1;
        ctrl.alu_src_pc = 1'b1;   // A=PC
        ctrl.uses_rs1   = 1'b0;
        ctrl.uses_rs2   = 1'b0;
        imm             = imm_u(ins);
      end

      7'b1101111: begin // JAL
        ctrl.reg_write  = 1'b1;
        ctrl.wb_sel     = WB_PC4;
        ctrl.jump       = 1'b1;
        ctrl.uses_rs1   = 1'b0;
        ctrl.uses_rs2   = 1'b0;
        imm             = imm_j(ins);
      end

      7'b1100111: begin // JALR
        ctrl.reg_write  = 1'b1;
        ctrl.wb_sel     = WB_PC4;
        ctrl.jump_reg   = 1'b1;
        ctrl.uses_rs1   = 1'b1;
        ctrl.uses_rs2   = 1'b0;
        imm             = imm_i(ins);
      end

      7'b1100011: begin // BRANCH
        ctrl.branch     = BR_NONE;
        ctrl.uses_rs1   = 1'b1;
        ctrl.uses_rs2   = 1'b1;
        imm             = imm_b(ins);
        unique case (funct3)
          3'b000: ctrl.branch = BR_BEQ;
          3'b001: ctrl.branch = BR_BNE;
          3'b100: ctrl.branch = BR_BLT;
          3'b101: ctrl.branch = BR_BGE;
          3'b110: ctrl.branch = BR_BLTU;
          3'b111: ctrl.branch = BR_BGEU;
          default: ctrl.branch = BR_NONE;
        endcase
      end

      7'b0000011: begin // LOAD
        ctrl.reg_write  = 1'b1;
        ctrl.mem_read   = 1'b1;
        ctrl.mem_funct3 = funct3;
        ctrl.wb_sel     = WB_MEM;
        ctrl.alu_op     = ALU_ADD;
        ctrl.alu_src_imm= 1'b1;
        ctrl.alu_src_pc = 1'b0;
        ctrl.uses_rs1   = 1'b1;
        ctrl.uses_rs2   = 1'b0;
        imm             = imm_i(ins);
      end

      7'b0100011: begin // STORE
        ctrl.mem_write  = 1'b1;
        ctrl.mem_funct3 = funct3;
        ctrl.alu_op     = ALU_ADD;
        ctrl.alu_src_imm= 1'b1;
        ctrl.alu_src_pc = 1'b0;
        ctrl.uses_rs1   = 1'b1;
        ctrl.uses_rs2   = 1'b1;
        imm             = imm_s(ins);
      end

      7'b0010011: begin // OP-IMM
        ctrl.reg_write  = 1'b1;
        ctrl.wb_sel     = WB_ALU;
        ctrl.alu_src_imm= 1'b1;
        ctrl.alu_src_pc = 1'b0;
        ctrl.uses_rs1   = 1'b1;
        ctrl.uses_rs2   = 1'b0;
        imm             = imm_i(ins);

        unique case (funct3)
          3'b000: ctrl.alu_op = ALU_ADD; // ADDI
          3'b010: ctrl.alu_op = ALU_SLT; // SLTI
          3'b011: ctrl.alu_op = ALU_SLTU;// SLTIU
          3'b100: ctrl.alu_op = ALU_XOR; // XORI
          3'b110: ctrl.alu_op = ALU_OR;  // ORI
          3'b111: ctrl.alu_op = ALU_AND; // ANDI
          3'b001: ctrl.alu_op = ALU_SLL; // SLLI (funct7 must be 0)
          3'b101: ctrl.alu_op = (funct7[5] ? ALU_SRA : ALU_SRL); // SRAI/SRLI
          default: ctrl.alu_op = ALU_ADD;
        endcase
      end

      7'b0110011: begin // OP
        ctrl.reg_write  = 1'b1;
        ctrl.wb_sel     = WB_ALU;
        ctrl.alu_src_imm= 1'b0;
        ctrl.alu_src_pc = 1'b0;
        ctrl.uses_rs1   = 1'b1;
        ctrl.uses_rs2   = 1'b1;

        unique case (funct3)
          3'b000: ctrl.alu_op = (funct7[5] ? ALU_SUB : ALU_ADD);
          3'b001: ctrl.alu_op = ALU_SLL;
          3'b010: ctrl.alu_op = ALU_SLT;
          3'b011: ctrl.alu_op = ALU_SLTU;
          3'b100: ctrl.alu_op = ALU_XOR;
          3'b101: ctrl.alu_op = (funct7[5] ? ALU_SRA : ALU_SRL);
          3'b110: ctrl.alu_op = ALU_OR;
          3'b111: ctrl.alu_op = ALU_AND;
          default: ctrl.alu_op = ALU_ADD;
        endcase
      end

      default: begin
        // unsupported -> NOP
        ctrl = '0;
        imm  = 32'd0;
      end

    endcase
  end

endmodule

`default_nettype wire
