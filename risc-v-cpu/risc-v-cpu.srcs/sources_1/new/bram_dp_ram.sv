`timescale 1ns/1ps


module bram_dp_ram #(
  parameter int WORDS = 16384,               // 64 KiB / 4 = 16384 words
  parameter string INIT_HEX = "prog.hex"     // hex file for $readmemh
)(
  input  logic        clk,

  // Port A (Instruction) - read-only
  input  logic        a_en,
  input  logic [31:0] a_addr,
  output logic [31:0] a_rdata,

  // Port B (Data) - read/write with byte strobes
  input  logic        b_en,
  input  logic        b_we,
  input  logic [3:0]  b_wstrb,
  input  logic [31:0] b_addr,
  input  logic [31:0] b_wdata,
  output logic [31:0] b_rdata
);

  localparam int ADDR_LSB = 2;
  localparam int ADDR_W   = $clog2(WORDS);

  (* ram_style="block" *) logic [31:0] mem [0:WORDS-1];

  // Optional init for FPGA BRAM (Vivado supports this for many flows)
  initial begin
    $readmemh(INIT_HEX, mem);
  end

  // Registered word addresses (synchronous read)
  logic [ADDR_W-1:0] a_addr_q;
  logic [ADDR_W-1:0] b_addr_q;

  wire [ADDR_W-1:0] a_word = a_addr[ADDR_LSB +: ADDR_W];
  wire [ADDR_W-1:0] b_word = b_addr[ADDR_LSB +: ADDR_W];

  always_ff @(posedge clk) begin
    if (a_en) a_addr_q <= a_word;
    if (b_en) b_addr_q <= b_word;

    if (b_en && b_we) begin
      if (b_wstrb[0]) mem[b_word][7:0]   <= b_wdata[7:0];
      if (b_wstrb[1]) mem[b_word][15:8]  <= b_wdata[15:8];
      if (b_wstrb[2]) mem[b_word][23:16] <= b_wdata[23:16];
      if (b_wstrb[3]) mem[b_word][31:24] <= b_wdata[31:24];
    end
  end

  // Combinational read from registered address -> 1-cycle latency overall
  always_comb begin
    a_rdata = mem[a_addr_q];
    b_rdata = mem[b_addr_q];
  end

endmodule

`default_nettype wire

