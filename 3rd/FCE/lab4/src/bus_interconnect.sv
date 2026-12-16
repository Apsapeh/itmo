module bus_interconnect (  
    input   logic               clk_i,
    input   logic               rst_n_i,
    input   logic   [7:0]       addr_i,
    input   logic   [31:0]      wdata_i,
    input   logic               write_i,
    input   logic               valid_i,
    output  logic   [31:0]      rdata_o
);

    /* ===> Defices <=== */
    // lab 1
    logic [31:0] mux_rdata;
    logic        mux_valid;
    mux_wrapper mux_wrapper (
        .clk_i  (clk_i),
        .rst_n_i(rst_n_i),
        .addr_i (addr_i),
        .wdata_i(wdata_i),
        .write_i(write_i),
        .valid_i(mux_valid),
        .rdata_o(mux_rdata)
    );

    // lab 2
    logic [31:0] calc_rdata;
    logic        calc_valid;
    calc_wrapper calc_wrapper (
        .clk_i  (clk_i),
        .rst_n_i(rst_n_i),
        .addr_i (addr_i),
        .wdata_i(wdata_i),
        .write_i(write_i),
        .valid_i(calc_valid),
        .rdata_o(calc_rdata)
    );

    // lab 3 
    logic [31:0] calc_pipe_rdata;
    logic        calc_pipe_valid;
    calc_pipe_wrapper calc_pipe_wrapper (
        .clk_i  (clk_i),
        .rst_n_i(rst_n_i),
        .addr_i (addr_i),
        .wdata_i(wdata_i),
        .write_i(write_i),
        .valid_i(calc_pipe_valid),
        .rdata_o(calc_pipe_rdata)
    );

    /* ===> Interconnect <=== */
    logic [2:0] dev_idx, dev_idx_next;
    assign dev_idx_next = addr_i[7:5];
    always_ff @(posedge clk_i) begin
        if (~rst_n_i) 
            dev_idx <= '0;
        else if (valid_i)
            dev_idx <= dev_idx_next;
    end

    always_comb begin
        mux_valid       = '0;
        calc_valid      = '0;
        calc_pipe_valid = '0;

        case (dev_idx)
            // 0x00..0x1F - mux (lab 1) 
            3'd0: begin
                mux_valid = valid_i;
                rdata_o = mux_rdata;
            end
    
            // 0x20..0x3F - calc (lab 2)
            3'd1: begin
                calc_valid = valid_i; 
                rdata_o = calc_rdata;
            end

            // 0x40..0x5F - calc_pipe (lab 3)
            3'd2: begin
                calc_pipe_valid = valid_i; 
                rdata_o = calc_pipe_rdata;
            end

            // 0x60..0xFF - RESERVED
            default: begin
                rdata_o = '0;
            end
        endcase 
    end

endmodule
