`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/26/2025 03:07:55 PM
// Design Name: 
// Module Name: imem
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


module imem(
input logic clk,
input logic [31:0] addr,
output logic [31:0] rdata
    );
    
    
    localparam int depth = 256;
    logic [31:0] mem [0:depth-1];
    logic [$clog2(depth)-1:0] word_addr;
    assign word_addr = addr >> 2;
    
    initial begin
        mem[0] = 32'h1111_1111;
        mem[1] = 32'h2222_2222;
        mem[2] = 32'h3333_3333;
        mem[3] = 32'h4444_4444;
    end
    
    
    always_ff @(posedge clk) begin
    rdata <= mem[word_addr];
    
    end
endmodule
