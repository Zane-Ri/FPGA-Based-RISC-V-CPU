`timescale 1ns/1ps
`default_nettype none

module mmio (
  input  logic        clk,
  input  logic        rst_n,

  // CPU data port request (already aligned to 1-cycle response model)
  input  logic        req_en,
  input  logic        req_we,
  input  logic [31:0] req_addr,
  input  logic [31:0] req_wdata,
  input  logic [3:0]  req_wstrb,

  // MMIO read data (combinational from registered request)
  output logic [31:0] mmio_rdata,

  // UART TX
  output logic        uart_tx_start,
  output logic [7:0]  uart_tx_data,
  input  logic        uart_tx_ready,

  // LED GPIO
  output logic [3:0]  led
);

  localparam logic [31:0] UART_TX   = 32'h1000_0000;
  localparam logic [31:0] UART_STAT = 32'h1000_0004;
  localparam logic [31:0] LED_ADDR  = 32'h2000_0000;

  // Register request (like BRAM does: addr_q drives combinational read)
  logic        en_q, we_q;
  logic [31:0] addr_q, wdata_q;
  logic [3:0]  wstrb_q;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      en_q    <= 1'b0;
      we_q    <= 1'b0;
      addr_q  <= 32'd0;
      wdata_q <= 32'd0;
      wstrb_q <= 4'd0;
      led     <= 4'd0;
    end else begin
      en_q    <= req_en;
      we_q    <= req_we;
      addr_q  <= req_addr;
      wdata_q <= req_wdata;
      wstrb_q <= req_wstrb;

      // LED write
      if (req_en && req_we && (req_addr == LED_ADDR)) begin
        if (req_wstrb[0]) led <= req_wdata[3:0];
      end
    end
  end

  // UART start pulse (1 cycle) when CPU writes UART_TX and tx is ready
  always_comb begin
    uart_tx_start = 1'b0;
    uart_tx_data  = 8'd0;

    if (en_q && we_q && (addr_q == UART_TX) && uart_tx_ready) begin
      // Use registered write data so timing is clean
      uart_tx_start = 1'b1;
      uart_tx_data  = wdata_q[7:0];
    end
  end

  // MMIO read (combinational from registered request)
  always_comb begin
    mmio_rdata = 32'd0;

    if (en_q && !we_q) begin
      unique case (addr_q)
        UART_STAT: mmio_rdata = {31'd0, uart_tx_ready};
        default:   mmio_rdata = 32'd0;
      endcase
    end
  end

endmodule

`default_nettype wire
