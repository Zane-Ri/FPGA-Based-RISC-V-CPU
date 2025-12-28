`timescale 1ns/1ps
`default_nettype none

module uart_tx #(
  parameter int CLK_HZ  = 100_000_000,
  parameter int BAUD    = 115200
)(
  input  logic clk,
  input  logic rst_n,

  input  logic       tx_start,
  input  logic [7:0] tx_data,
  output logic       tx_ready,

  output logic tx
);

  localparam int DIV = (CLK_HZ + (BAUD/2)) / BAUD;
  localparam int DIV_W = $clog2(DIV);

  logic [DIV_W-1:0] baud_cnt;
  logic [3:0]       bit_idx;
  logic [9:0]       shifter;
  logic             busy;

  assign tx_ready = ~busy;
  assign tx       = shifter[0];

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      baud_cnt <= '0;
      bit_idx  <= '0;
      shifter  <= 10'b1111111111;
      busy     <= 1'b0;
    end else begin
      if (!busy) begin
        shifter <= 10'b1111111111;
        baud_cnt <= '0;
        bit_idx <= '0;

        if (tx_start) begin
          // {stop, data[7:0], start}
          shifter <= {1'b1, tx_data, 1'b0};
          busy <= 1'b1;
        end
      end else begin
        if (baud_cnt == DIV-1) begin
          baud_cnt <= '0;
          shifter  <= {1'b1, shifter[9:1]};
          bit_idx  <= bit_idx + 4'd1;

          if (bit_idx == 4'd9) begin
            busy <= 1'b0;
          end
        end else begin
          baud_cnt <= baud_cnt + 1;
        end
      end
    end
  end

endmodule

`default_nettype wire
