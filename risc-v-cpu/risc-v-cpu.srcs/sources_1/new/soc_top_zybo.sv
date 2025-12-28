`timescale 1ns/1ps
`default_nettype none

module soc_top_zybo #(
  parameter int    CLK_HZ   = 125_000_000,  // set to your actual board clock
  parameter int    BAUD     = 115200,
  parameter int    RAM_WORDS= 16384,
  parameter string INIT_HEX = "prog.hex"
)(
  input  logic clk,
  input  logic rst_n,       // active-low reset

  output logic uart_tx,
  output logic [3:0] led
);

  // ----------------------------
  // Core <-> memories
  // ----------------------------
  logic [31:0] imem_addr, imem_rdata;

  logic        dmem_valid, dmem_we;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0]  dmem_wstrb;

  rv32_core u_core (
    .clk       (clk),
    .rst_n     (rst_n),
    .imem_addr (imem_addr),
    .imem_rdata(imem_rdata),
    .dmem_valid(dmem_valid),
    .dmem_we   (dmem_we),
    .dmem_addr (dmem_addr),
    .dmem_wdata(dmem_wdata),
    .dmem_wstrb(dmem_wstrb),
    .dmem_rdata(dmem_rdata)
  );

  // ----------------------------
  // Address decode
  // ----------------------------
  localparam logic [31:0] RAM_BASE = 32'h0000_0000;
  localparam logic [31:0] RAM_MASK = 32'hFFFF_0000; // 64KiB region check
  localparam logic [31:0] UART_BASE= 32'h1000_0000;
  localparam logic [31:0] LED_BASE = 32'h2000_0000;

  logic is_ram, is_mmio;
  always_comb begin
    is_ram  = ((dmem_addr & RAM_MASK) == RAM_BASE);
    is_mmio = !is_ram;
  end

  // Register select like RAM does, so rdata matches 1-cycle model
  logic sel_ram_q, sel_mmio_q;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      sel_ram_q  <= 1'b0;
      sel_mmio_q <= 1'b0;
    end else begin
      sel_ram_q  <= dmem_valid && is_ram;
      sel_mmio_q <= dmem_valid && is_mmio;
    end
  end

  // ----------------------------
  // RAM (Port A = imem, Port B = dmem)
  // ----------------------------
  logic [31:0] ram_a_rdata, ram_b_rdata;

  bram_dp_ram #(
    .WORDS   (RAM_WORDS),
    .INIT_HEX(INIT_HEX)
  ) u_ram (
    .clk    (clk),

    .a_en   (1'b1),
    .a_addr (imem_addr),
    .a_rdata(ram_a_rdata),

    .b_en   (dmem_valid && is_ram),
    .b_we   (dmem_we && is_ram),
    .b_wstrb(dmem_wstrb),
    .b_addr (dmem_addr),
    .b_wdata(dmem_wdata),
    .b_rdata(ram_b_rdata)
  );

  assign imem_rdata = ram_a_rdata;

  // ----------------------------
  // UART + LED MMIO
  // ----------------------------
  logic [31:0] mmio_rdata;
  logic        uart_tx_start;
  logic [7:0]  uart_tx_data;
  logic        uart_tx_ready;

  uart_tx #(
    .CLK_HZ(CLK_HZ),
    .BAUD  (BAUD)
  ) u_uart (
    .clk      (clk),
    .rst_n    (rst_n),
    .tx_start (uart_tx_start),
    .tx_data  (uart_tx_data),
    .tx_ready (uart_tx_ready),
    .tx       (uart_tx)
  );

  mmio u_mmio (
    .clk          (clk),
    .rst_n        (rst_n),

    .req_en       (dmem_valid && is_mmio),
    .req_we       (dmem_we),
    .req_addr     (dmem_addr),
    .req_wdata    (dmem_wdata),
    .req_wstrb    (dmem_wstrb),

    .mmio_rdata   (mmio_rdata),

    .uart_tx_start(uart_tx_start),
    .uart_tx_data (uart_tx_data),
    .uart_tx_ready(uart_tx_ready),

    .led          (led)
  );

  // ----------------------------
  // Return data to core (1-cycle model using sel_*_q)
  // ----------------------------
  always_comb begin
    if (sel_ram_q)       dmem_rdata = ram_b_rdata;
    else if (sel_mmio_q) dmem_rdata = mmio_rdata;
    else                 dmem_rdata = 32'd0;
  end

endmodule

`default_nettype wire
