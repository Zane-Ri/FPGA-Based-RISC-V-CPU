`timescale 1ns/1ps
`default_nettype none

module rv32_core (
  input  logic        clk,
  input  logic        rst_n,

  // Instruction memory (synchronous 1-cycle via bram module)
  output logic [31:0] imem_addr,
  input  logic [31:0] imem_rdata,

  // Data memory / MMIO (synchronous 1-cycle via soc wrapper)
  output logic        dmem_valid,
  output logic        dmem_we,
  output logic [31:0] dmem_addr,
  output logic [31:0] dmem_wdata,
  output logic [3:0]  dmem_wstrb,
  input  logic [31:0] dmem_rdata
);
  import rv32_pkg::*;

  // ---------------------------
  // IF stage (fetch address)
  // ---------------------------
  logic [31:0] pc_f;

  // IF/ID
  logic        if_id_valid;
  logic [31:0] if_id_pc;
  logic [31:0] if_id_ins;

  // Track the PC value that produced the current imem_rdata (one-cycle behind pc_f update)
  logic [31:0] pc_fetch_q;

  // ID decode outputs
  ctrl_t       id_ctrl;
  logic [31:0] id_imm;
  logic [4:0]  id_rs1, id_rs2, id_rd;

  // Register file
  logic [31:0] rs1_rdata, rs2_rdata;

  // ID/EX
  logic        id_ex_valid;
  ctrl_t       id_ex_ctrl;
  logic [31:0] id_ex_pc;
  logic [31:0] id_ex_imm;
  logic [31:0] id_ex_rs1_val;
  logic [31:0] id_ex_rs2_val;
  logic [4:0]  id_ex_rs1, id_ex_rs2, id_ex_rd;

  // EX/MEM
  logic        ex_mem_valid;
  ctrl_t       ex_mem_ctrl;
  logic [31:0] ex_mem_alu_y;
  logic [31:0] ex_mem_store_val;
  logic [31:0] ex_mem_pc4;
  logic [4:0]  ex_mem_rd;

  // MEM/WB
  logic        mem_wb_valid;
  ctrl_t       mem_wb_ctrl;
  logic [31:0] mem_wb_alu_y;
  logic [31:0] mem_wb_mem_raw;
  logic [31:0] mem_wb_pc4;
  logic [4:0]  mem_wb_rd;
  logic [1:0]  mem_wb_addr_low;

  // Writeback
  logic [31:0] wb_data;
  logic        wb_we;

  // ---------------------------
  // Instruction fetch wiring
  // ---------------------------
  assign imem_addr = pc_f;

  // ---------------------------
  // Decode
  // ---------------------------
  rv32_decoder u_dec (
    .ins (if_id_ins),
    .ctrl(id_ctrl),
    .imm (id_imm),
    .rs1 (id_rs1),
    .rs2 (id_rs2),
    .rd  (id_rd)
  );

  rv32_regfile u_rf (
    .clk      (clk),
    .rst_n    (rst_n),
    .rs1      (id_rs1),
    .rs2      (id_rs2),
    .rs1_rdata(rs1_rdata),
    .rs2_rdata(rs2_rdata),
    .rd_we    (wb_we),
    .rd       (mem_wb_rd),
    .rd_wdata (wb_data)
  );

  // ---------------------------
  // Load-use hazard stall
  // If EX stage is a load, and ID wants that rd, stall 1 cycle.
  // ---------------------------
  logic stall;
  always_comb begin
    stall = 1'b0;
    if (if_id_valid && id_ex_valid && id_ex_ctrl.mem_read && (id_ex_rd != 5'd0)) begin
      if ((id_ctrl.uses_rs1 && (id_rs1 == id_ex_rd)) ||
          (id_ctrl.uses_rs2 && (id_rs2 == id_ex_rd))) begin
        stall = 1'b1;
      end
    end
  end

  // ---------------------------
  // Forwarding into EX stage
  // ---------------------------
  logic [1:0] fwd_a_sel, fwd_b_sel;

  rv32_forwarding u_fwd (
    .ex_mem_reg_write (ex_mem_valid && ex_mem_ctrl.reg_write),
    .ex_mem_rd        (ex_mem_rd),
    .mem_wb_reg_write (mem_wb_valid && mem_wb_ctrl.reg_write),
    .mem_wb_rd        (mem_wb_rd),
    .id_ex_rs1        (id_ex_rs1),
    .id_ex_rs2        (id_ex_rs2),
    .fwd_a_sel        (fwd_a_sel),
    .fwd_b_sel        (fwd_b_sel)
  );

  // Select forwarded base operands
  logic [31:0] ex_rs1_base, ex_rs2_base;
  logic [31:0] mem_wb_result;  // the value that will be written back

  // Precompute final WB result for forwarding
  // (safe because mem_wb_* are regs from prior stages)
  always_comb begin
    unique case (mem_wb_ctrl.wb_sel)
      WB_ALU: mem_wb_result = mem_wb_alu_y;
      WB_PC4: mem_wb_result = mem_wb_pc4;
      WB_MEM: mem_wb_result = 32'd0; // replaced below after load extract
      default: mem_wb_result = mem_wb_alu_y;
    endcase
  end

  // Load extraction
  function automatic logic [31:0] load_extract(
    input logic [31:0] raw,
    input logic [2:0]  funct3,
    input logic [1:0]  addr_low
  );
    logic [31:0] shifted;
    logic [7:0]  b;
    logic [15:0] h;
    begin
      shifted = raw >> (addr_low * 8);
      b = shifted[7:0];
      h = shifted[15:0];

      unique case (funct3)
        3'b000: load_extract = {{24{b[7]}}, b};       // LB
        3'b001: load_extract = {{16{h[15]}}, h};      // LH
        3'b010: load_extract = shifted;               // LW (assumes aligned)
        3'b100: load_extract = {24'd0, b};            // LBU
        3'b101: load_extract = {16'd0, h};            // LHU
        default: load_extract = shifted;
      endcase
    end
  endfunction

  logic [31:0] mem_wb_load_val;
  assign mem_wb_load_val = load_extract(mem_wb_mem_raw, mem_wb_ctrl.mem_funct3, mem_wb_addr_low);

  always_comb begin
    if (mem_wb_ctrl.wb_sel == WB_MEM) mem_wb_result = mem_wb_load_val;
  end

  // Operand forwarding muxes
  always_comb begin
    // A
    unique case (fwd_a_sel)
      2'b10: ex_rs1_base = ex_mem_alu_y;
      2'b01: ex_rs1_base = mem_wb_result;
      default: ex_rs1_base = id_ex_rs1_val;
    endcase

    // B (also used as store value base)
    unique case (fwd_b_sel)
      2'b10: ex_rs2_base = ex_mem_alu_y;
      2'b01: ex_rs2_base = mem_wb_result;
      default: ex_rs2_base = id_ex_rs2_val;
    endcase
  end

  // ---------------------------
  // EX stage: ALU + branch/jump
  // ---------------------------
  logic [31:0] alu_a, alu_b, alu_y;
  logic [31:0] pc4_ex;

  assign pc4_ex = id_ex_pc + 32'd4;

  always_comb begin
    // If instruction doesn't use rs1 and isn't PC-based, treat A as 0 (for LUI etc.)
    if (id_ex_ctrl.alu_src_pc) alu_a = id_ex_pc;
    else if (!id_ex_ctrl.uses_rs1) alu_a = 32'd0;
    else alu_a = ex_rs1_base;

    alu_b = id_ex_ctrl.alu_src_imm ? id_ex_imm : ex_rs2_base;
  end

  rv32_alu u_alu (
    .a (alu_a),
    .b (alu_b),
    .op(id_ex_ctrl.alu_op),
    .y (alu_y)
  );

  // Branch decision (uses forwarded operands)
  logic br_taken;
  always_comb begin
    br_taken = 1'b0;
    unique case (id_ex_ctrl.branch)
      BR_BEQ:  br_taken = (ex_rs1_base == ex_rs2_base);
      BR_BNE:  br_taken = (ex_rs1_base != ex_rs2_base);
      BR_BLT:  br_taken = ($signed(ex_rs1_base) < $signed(ex_rs2_base));
      BR_BGE:  br_taken = ($signed(ex_rs1_base) >= $signed(ex_rs2_base));
      BR_BLTU: br_taken = (ex_rs1_base < ex_rs2_base);
      BR_BGEU: br_taken = (ex_rs1_base >= ex_rs2_base);
      default: br_taken = 1'b0;
    endcase
  end

  logic        redirect;
  logic [31:0] redirect_pc;

  always_comb begin
    redirect    = 1'b0;
    redirect_pc = pc_f + 32'd4; // default

    if (id_ex_valid && (id_ex_ctrl.jump || id_ex_ctrl.jump_reg || (id_ex_ctrl.branch != BR_NONE))) begin
      if (id_ex_ctrl.jump) begin
        redirect    = 1'b1;
        redirect_pc = id_ex_pc + id_ex_imm;
      end else if (id_ex_ctrl.jump_reg) begin
        redirect    = 1'b1;
        redirect_pc = (ex_rs1_base + id_ex_imm) & 32'hFFFF_FFFE;
      end else if (id_ex_ctrl.branch != BR_NONE) begin
        if (br_taken) begin
          redirect    = 1'b1;
          redirect_pc = id_ex_pc + id_ex_imm;
        end
      end
    end
  end

  // Flush IF/ID and ID/EX on redirect
  logic flush;
  assign flush = redirect;

  // ---------------------------
  // MEM stage: generate store strobes/data
  // ---------------------------
  function automatic logic [3:0] store_strb(input logic [2:0] funct3, input logic [1:0] addr_low);
    logic [3:0] s;
    begin
      s = 4'b0000;
      unique case (funct3)
        3'b000: s = (4'b0001 << addr_low);                  // SB
        3'b001: s = (addr_low[1] ? 4'b1100 : 4'b0011);      // SH (assumes aligned to 2)
        3'b010: s = 4'b1111;                                // SW (assumes aligned to 4)
        default: s = 4'b0000;
      endcase
      store_strb = s;
    end
  endfunction

  function automatic logic [31:0] store_wdata_pack(input logic [2:0] funct3, input logic [31:0] val, input logic [1:0] addr_low);
    logic [31:0] w;
    begin
      unique case (funct3)
        3'b000: begin // SB replicate byte into lane
          w = {4{val[7:0]}};
          w = w << (addr_low*8);
        end
        3'b001: begin // SH replicate halfword
          w = {2{val[15:0]}};
          w = w << (addr_low[1]*16);
        end
        default: w = val; // SW
      endcase
      store_wdata_pack = w;
    end
  endfunction

  // Data memory interface driven from EX/MEM regs
  always_comb begin
    dmem_valid = ex_mem_valid && (ex_mem_ctrl.mem_read || ex_mem_ctrl.mem_write);
    dmem_we    = ex_mem_valid && ex_mem_ctrl.mem_write;
    dmem_addr  = ex_mem_alu_y;
    dmem_wstrb = dmem_we ? store_strb(ex_mem_ctrl.mem_funct3, ex_mem_alu_y[1:0]) : 4'b0000;
    dmem_wdata = dmem_we ? store_wdata_pack(ex_mem_ctrl.mem_funct3, ex_mem_store_val, ex_mem_alu_y[1:0]) : 32'd0;
  end

  // ---------------------------
  // WB stage
  // ---------------------------
  always_comb begin
    wb_we = mem_wb_valid && mem_wb_ctrl.reg_write;

    unique case (mem_wb_ctrl.wb_sel)
      WB_ALU: wb_data = mem_wb_alu_y;
      WB_PC4: wb_data = mem_wb_pc4;
      WB_MEM: wb_data = mem_wb_load_val;
      default: wb_data = mem_wb_alu_y;
    endcase
  end

  // ---------------------------
  // Pipeline registers
  // ---------------------------
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      pc_f        <= 32'd0;
      pc_fetch_q  <= 32'd0;

      if_id_valid <= 1'b0;
      if_id_pc    <= 32'd0;
      if_id_ins   <= 32'h0000_0013; // NOP (ADDI x0,x0,0)

      id_ex_valid <= 1'b0;
      id_ex_ctrl  <= '0;
      id_ex_pc    <= 32'd0;
      id_ex_imm   <= 32'd0;
      id_ex_rs1_val <= 32'd0;
      id_ex_rs2_val <= 32'd0;
      id_ex_rs1   <= 5'd0;
      id_ex_rs2   <= 5'd0;
      id_ex_rd    <= 5'd0;

      ex_mem_valid <= 1'b0;
      ex_mem_ctrl  <= '0;
      ex_mem_alu_y <= 32'd0;
      ex_mem_store_val <= 32'd0;
      ex_mem_pc4   <= 32'd0;
      ex_mem_rd    <= 5'd0;

      mem_wb_valid <= 1'b0;
      mem_wb_ctrl  <= '0;
      mem_wb_alu_y <= 32'd0;
      mem_wb_mem_raw <= 32'd0;
      mem_wb_pc4   <= 32'd0;
      mem_wb_rd    <= 5'd0;
      mem_wb_addr_low <= 2'd0;

    end else begin
      // capture fetch PC that will correspond to imem_rdata during the *next* cycle
      pc_fetch_q <= pc_f;

      // PC update
      if (flush) begin
        pc_f <= redirect_pc;
      end else if (!stall) begin
        pc_f <= pc_f + 32'd4;
      end

      // IF/ID update
      if (flush) begin
        if_id_valid <= 1'b0;
        if_id_ins   <= 32'h0000_0013;
        if_id_pc    <= 32'd0;
      end else if (!stall) begin
        if_id_valid <= 1'b1;
        if_id_ins   <= imem_rdata;
        if_id_pc    <= pc_fetch_q; // old value (the PC that produced imem_rdata)
      end

      // ID/EX update (bubble on stall or flush)
      if (flush) begin
        id_ex_valid <= 1'b0;
        id_ex_ctrl  <= '0;
        id_ex_pc    <= 32'd0;
        id_ex_imm   <= 32'd0;
        id_ex_rs1_val <= 32'd0;
        id_ex_rs2_val <= 32'd0;
        id_ex_rs1   <= 5'd0;
        id_ex_rs2   <= 5'd0;
        id_ex_rd    <= 5'd0;
      end else if (stall) begin
        id_ex_valid <= 1'b0; // insert bubble
        id_ex_ctrl  <= '0;
      end else begin
        id_ex_valid   <= if_id_valid;
        id_ex_ctrl    <= id_ctrl;
        id_ex_pc      <= if_id_pc;
        id_ex_imm     <= id_imm;
        id_ex_rs1_val <= rs1_rdata;
        id_ex_rs2_val <= rs2_rdata;
        id_ex_rs1     <= id_rs1;
        id_ex_rs2     <= id_rs2;
        id_ex_rd      <= id_rd;
      end

      // EX/MEM update
      ex_mem_valid     <= id_ex_valid;
      ex_mem_ctrl      <= id_ex_ctrl;
      ex_mem_alu_y     <= alu_y;
      ex_mem_store_val <= ex_rs2_base; // forwarded store value
      ex_mem_pc4       <= pc4_ex;
      ex_mem_rd        <= id_ex_rd;

      // MEM/WB update
      mem_wb_valid     <= ex_mem_valid;
      mem_wb_ctrl      <= ex_mem_ctrl;
      mem_wb_alu_y     <= ex_mem_alu_y;
      mem_wb_mem_raw   <= dmem_rdata;
      mem_wb_pc4       <= ex_mem_pc4;
      mem_wb_rd        <= ex_mem_rd;
      mem_wb_addr_low  <= ex_mem_alu_y[1:0];
    end
  end

endmodule

`default_nettype wire
