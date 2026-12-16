module bus (  
    input   logic               clk_i,
    input   logic               rst_n_i,
    // host request
    input   logic               req_i,
    input   logic               req_write_i,
    input   logic   [7:0]       req_addr_i,
    input   logic   [31:0]      req_wdata_i,
    output  logic               req_is_ready_o,
    output  logic               req_is_done_o,
    output  logic   [31:0]      req_rdata_o
);
    localparam N_DEV = 3;

    // device index = addr_i[7:5]
    localparam MUX_DEV       = 0;   // 0x00..0x1F
    localparam CALC_DEV      = 1;   // 0x20..0x3F
    localparam CALC_PIPE_DEV = 2;   // 0x40..0x5F

    /* ===> Master <=== */
    logic [7:0]  addr;
    logic [31:0] wdata;
    logic        write;
    logic        valid;
    logic [31:0] rdata;

    bus_master master (
        .clk_i         (clk_i),
        .rst_n_i       (rst_n_i),
        .req_i         (req_i),
        .req_write_i   (req_write_i),
        .req_addr_i    (req_addr_i),
        .req_wdata_i   (req_wdata_i),
        .req_is_ready_o(req_is_ready_o),
        .req_is_done_o (req_is_done_o),
        .req_rdata_o   (req_rdata_o),
        .addr_o        (addr),
        .wdata_o       (wdata),
        .write_o       (write),
        .valid_o       (valid),
        .rdata_i       (rdata)
    );

    /* ===> Interconnect <=== */
    logic [7:0]  dev_addr;
    logic [31:0] dev_wdata;
    logic        dev_write;
    logic [N_DEV-1:0]       dev_valid;
    logic [N_DEV-1:0][31:0] dev_rdata;

    bus_interconnect ic (
        .clk_i      (clk_i),
        .rst_n_i    (rst_n_i),
        .addr_i     (addr),
        .wdata_i    (wdata),
        .write_i    (write),
        .valid_i    (valid),
        .rdata_o    (rdata),
        .dev_addr_o (dev_addr),
        .dev_wdata_o(dev_wdata),
        .dev_write_o(dev_write),
        .dev_valid_o(dev_valid),
        .dev_rdata_i(dev_rdata)
    );

    /* ===> Devices <=== */
    // lab 1
    mux_wrapper mux_wrapper (
        .clk_i  (clk_i),
        .rst_n_i(rst_n_i),
        .addr_i (dev_addr),
        .wdata_i(dev_wdata),
        .write_i(dev_write),
        .valid_i(dev_valid[MUX_DEV]),
        .rdata_o(dev_rdata[MUX_DEV])
    );

    // lab 2
    calc_wrapper calc_wrapper (
        .clk_i  (clk_i),
        .rst_n_i(rst_n_i),
        .addr_i (dev_addr),
        .wdata_i(dev_wdata),
        .write_i(dev_write),
        .valid_i(dev_valid[CALC_DEV]),
        .rdata_o(dev_rdata[CALC_DEV])
    );

    // lab 3
    calc_pipe_wrapper calc_pipe_wrapper (
        .clk_i  (clk_i),
        .rst_n_i(rst_n_i),
        .addr_i (dev_addr),
        .wdata_i(dev_wdata),
        .write_i(dev_write),
        .valid_i(dev_valid[CALC_PIPE_DEV]),
        .rdata_o(dev_rdata[CALC_PIPE_DEV])
    );

endmodule