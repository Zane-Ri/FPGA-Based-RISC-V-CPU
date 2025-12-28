`timescale 1ns/1ps
`default_nettype none

module rv32_alu (
  input  logic [31:0] a,
  input  logic [31:0] b,
  input  rv32_pkg::alu_op_t op,
  output logic [31:0] y
);
  import rv32_pkg::*;

  always_comb begin
    unique case (op)
      ALU_ADD:  y = a + b;
      ALU_SUB:  y = a - b;
      ALU_AND:  y = a & b;
      ALU_OR:   y = a | b;
      ALU_XOR:  y = a ^ b;
      ALU_SLL:  y = a << b[4:0];
      ALU_SRL:  y = a >> b[4:0];
      ALU_SRA:  y = $signed(a) >>> b[4:0];
      ALU_SLT:  y = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
      ALU_SLTU: y = (a < b) ? 32'd1 : 32'd0;
      default:  y = 32'd0;
    endcase
  end

endmodule

`default_nettype wire

