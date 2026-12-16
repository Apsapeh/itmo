module calc_wrapper (  
    input   logic               clk_i,
    input   logic               rst_n_i,
    input   logic   [7:0]       addr_i,
    input   logic   [31:0]      wdata_i,
    input   logic               write_i,
    input   logic               valid_i,
    output  logic   [31:0]      rdata_o
);
    /* ===> Devices <=== */
    logic [2:0]         slave_reg_addr_i;
    logic               slave_reg_we_i;
    logic [31:0]        slave_reg_wdata_i;    
    logic [31:0]        slave_reg_rdata_o;    

    bus_slave #(
        .REG_AW(3)
     ) slave (
        .clk_i      (clk_i),
        .rst_n_i    (rst_n_i),
        .addr_i     (addr_i),
        .wdata_i    (wdata_i),
        .write_i    (write_i),
        .valid_i    (valid_i),
        .rdata_o    (rdata_o),
        .reg_addr_o (slave_reg_addr_i),
        .reg_we_o   (slave_reg_we_i),
        .reg_wdata_o(slave_reg_wdata_i),
        .reg_rdata_i(slave_reg_rdata_o)
    );

    logic [15:0] calc_a_o;
    logic [15:0] calc_b_o;
    logic        calc_start_o;
    logic [8:0]  calc_res_i;
    logic        calc_is_busy_i;
    logic        calc_is_done_i;
    calc calc (
        .clk_i    (clk_i),
        .rst_n_i  (rst_n_i),
        .a_i      (calc_a_o),
        .b_i      (calc_b_o),
        .start_i  (calc_start_o),
        .res_o    (calc_res_i),
        .is_busy_o(calc_is_busy_i),
        .is_done_o(calc_is_done_i)
    );

    /* ====> Registers <==== */
    // 0 - CTRL (w)
    logic        ctrl_start, ctrl_start_next;
    // 1 - STATUS (r)
    logic        status_is_done, status_is_done_next;
    // 2 - A (rw)
    logic [15:0] a, a_next;
    // 3 - B (rw)
    logic [15:0] b, b_next;
    // 4 - RESULT (r)
    logic [8:0]  result, result_next;

    assign calc_a_o     = a;
    assign calc_b_o     = b;
    assign calc_start_o = ctrl_start;
    assign result_next  = calc_is_done_i ? calc_res_i : result;

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            ctrl_start      <= '0;
            status_is_done  <= '0;
            a               <= '0;
            b               <= '0;
            result          <= '0;
        end else begin
            ctrl_start      <= ctrl_start_next;
            status_is_done  <= status_is_done_next;
            a               <= a_next;
            b               <= b_next;
            result          <= result_next;           
        end
    end

    // Read
    always_comb begin
        case (slave_reg_addr_i)
            3'd1:    slave_reg_rdata_o = {30'd0, calc_is_busy_i, status_is_done};
            3'd2:    slave_reg_rdata_o = {16'd0, a};
            3'd3:    slave_reg_rdata_o = {16'd0, b};
            3'd4:    slave_reg_rdata_o = {23'd0, result};
            default: slave_reg_rdata_o = '0;
        endcase
    end

    // Write
    always_comb begin
        ctrl_start_next     = '0;
        status_is_done_next = status_is_done;
        a_next              = a;
        b_next              = b;

        if (calc_is_done_i)                       // sticky until the next start
            status_is_done_next = 1'b1;

        if (slave_reg_we_i) begin
            case (slave_reg_addr_i)
                3'd0: if (slave_reg_wdata_i[0] && !calc_is_busy_i) begin
                          ctrl_start_next     = 1'b1;
                          status_is_done_next = 1'b0;
                      end
                3'd2: a_next = slave_reg_wdata_i[15:0];
                3'd3: b_next = slave_reg_wdata_i[15:0];
                default: ;
            endcase
        end
    end
    
endmodule