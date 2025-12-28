`timescale 1ns/1ps
`default_nettype none

module rv32_forwarding (
  input  logic       ex_mem_reg_write,
  input  logic [4:0] ex_mem_rd,
  input  logic       mem_wb_reg_write,
  input  logic [4:0] mem_wb_rd,

  input  logic [4:0] id_ex_rs1,
  input  logic [4:0] id_ex_rs2,

  output logic [1:0] fwd_a_sel, // 00: from ID/EX, 10: from EX/MEM, 01: from MEM/WB
  output logic [1:0] fwd_b_sel
);

  always_comb begin
    fwd_a_sel = 2'b00;
    fwd_b_sel = 2'b00;

    // EX hazard
    if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1))
      fwd_a_sel = 2'b10;
    else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1))
      fwd_a_sel = 2'b01;

    if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs2))
      fwd_b_sel = 2'b10;
    else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs2))
      fwd_b_sel = 2'b01;
  end

endmodule

`default_nettype wire
