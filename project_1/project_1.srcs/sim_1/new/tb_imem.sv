`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/26/2025 03:38:02 PM
// Design Name: 
// Module Name: tb_imem
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


`timescale 1ns/1ps

module tb_imem;

  logic        clk;
  logic [31:0] addr;
  logic [31:0] rdata;

  // Instantiate DUT
  imem dut (
    .clk   (clk),
    .addr  (addr),
    .rdata (rdata)
  );

  // 100 MHz clock (10 ns period)
  initial clk = 1'b0;
  always  #5 clk = ~clk;

  // Helper task: apply an address, then check rdata after the clock edge
  task automatic check_word(input logic [31:0] a, input logic [31:0] expected);
    begin
      addr = a;                 // set address BEFORE the rising edge
      @(posedge clk);           // DUT samples addr here
      #1;                       // wait 1ns so nonblocking assignment settles
      $display("addr=%h  rdata=%h  expected=%h", addr, rdata, expected);
      if (rdata !== expected) $fatal(1, "FAIL at addr=%h: got %h expected %h", a, rdata, expected);
    end
  endtask

  initial begin
    // Init inputs
    addr = 32'h0;

    // Initialize memory contents (hierarchical access into dut.mem)
    // Put recognizable values in word 0,1,2,...
    dut.mem[0] = 32'h1111_1111;   // addr 0x0
    dut.mem[1] = 32'h2222_2222;   // addr 0x4
    dut.mem[2] = 32'h3333_3333;   // addr 0x8

    // Give it a cycle to start cleanly
    @(posedge clk);

    // Checks (byte addresses)
    check_word(32'h0000_0000, 32'h1111_1111);
    check_word(32'h0000_0004, 32'h2222_2222);
    check_word(32'h0000_0008, 32'h3333_3333);

    $display("PASS");
    $finish;
  end

endmodule
