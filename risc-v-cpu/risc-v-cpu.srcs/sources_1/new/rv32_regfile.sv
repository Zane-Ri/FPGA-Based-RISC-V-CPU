`timescale 1ns/1ps
`default_nettype none

module rv32_regfile (
  input  logic        clk,
  input  logic        rst_n,

  input  logic  [4:0] rs1,
  input  logic  [4:0] rs2,
  output logic [31:0] rs1_rdata,
  output logic [31:0] rs2_rdata,

  input  logic        rd_we,
  input  logic  [4:0] rd,
  input  logic [31:0] rd_wdata
);

  logic [31:0] regs [0:31];

  // async read
  always_comb begin
    rs1_rdata = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    rs2_rdata = (rs2 == 5'd0) ? 32'd0 : regs[rs2];
  end

  // sync write
  integer i;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      for (i = 0; i < 32; i++) regs[i] <= 32'd0;
    end else begin
      if (rd_we && (rd != 5'd0)) regs[rd] <= rd_wdata;
      regs[5'd0] <= 32'd0;
    end
  end

endmodule

`default_nettype wire
