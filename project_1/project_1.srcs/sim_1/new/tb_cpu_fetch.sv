`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/26/2025 03:06:23 PM
// Design Name: 
// Module Name: tb_cpu_fetch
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

module tb_cpu_fetch;

    // Clock / reset
    logic clk;
    logic rst;

    // Interconnect wires
    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    logic [31:0] pc;
    logic [31:0] instr;

    // ----------------------------
    // Instantiate DUT: cpu_fetch
    // ----------------------------
    cpu_fetch cpu (
        .clk       (clk),
        .rst       (rst),
        .imem_rdata(imem_rdata),
        .imem_addr (imem_addr),
        .pc        (pc),
        .instr     (instr)
    );

    // ----------------------------
    // Instantiate instruction memory
    // ----------------------------
    imem mem (
        .clk  (clk),
        .addr (imem_addr),
        .rdata(imem_rdata)
    );

    // ----------------------------
    // Clock generation: 100 MHz
    // ----------------------------
    initial clk = 1'b0;
    always #5 clk = ~clk;   // 10 ns period

    // ----------------------------
    // Reset + run control
    // ----------------------------
    initial begin
        rst = 1'b1;

        // Hold reset for a few rising edges (sync reset)
        repeat (3) @(posedge clk);
        rst = 1'b0;

        // Run for some cycles
        repeat (20) @(posedge clk);

        $finish;
    end

    // ----------------------------
    // Debug printing (post-NBA)
    // ----------------------------
    initial begin
        $display(" time   rst  state   pc         imem_addr   imem_rdata  instr");
        $display("---------------------------------------------------------------");
    end

    always @(posedge clk) begin
        #1; // wait for nonblocking assignments to update
        $display("%5t   %0d    %0d   0x%08h  0x%08h  0x%08h  0x%08h",
                 $time, rst, cpu.state, pc, imem_addr, imem_rdata, instr);
    end

endmodule
