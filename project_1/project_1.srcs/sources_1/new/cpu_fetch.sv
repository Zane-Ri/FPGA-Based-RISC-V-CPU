
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/26/2025 05:28:21 PM
// Design Name: 
// Module Name: cpu_fetch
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


module cpu_fetch(
  input  logic        clk,
  input  logic        rst,
  input  logic [31:0] imem_rdata,
  output logic [31:0] imem_addr,
  output logic [31:0] pc,
  output logic [31:0] instr
    );
    
    typedef enum logic {S_FETCH, S_LATCH} state_t;
    state_t state = S_FETCH;
    assign imem_addr = pc;
    
    always_ff @(posedge clk) begin
    if (rst) begin
        pc <= 32'b0; 
        state <= S_FETCH;
        instr <= 32'b0;
        end else begin
        if (state == S_FETCH) begin
            state <= S_LATCH;
            end else begin
            instr <= imem_rdata;
            pc <= pc +4;
            state <= S_FETCH;
            end
        end
    end
endmodule
