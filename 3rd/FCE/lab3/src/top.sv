module top (
    input  logic clk_i,
    input  logic rst_n_i,
    input  wire  rx_wire_i,
    output wire  tx_wire_o
);
    /* ======> Devices <====== */
    logic [7:0]  in_bram_addr,  in_bram_addr_next;
    logic [31:0] in_bram_wdata, in_bram_wdata_next;
    logic        in_bram_we,    in_bram_we_next;
    logic [31:0] in_bram_rdata;
    
    bram #(
        .CELL_WIDTH(32),
        .CELL_COUNT(256)
     ) in_bram (
        .clk_i (clk_i),
        .addr_i(in_bram_addr),
        .wdata_i(in_bram_wdata),
        .we_i  (in_bram_we),
        .rdata_o(in_bram_rdata)
    );

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            in_bram_addr  <= '0;
            in_bram_wdata <= '0;
            in_bram_we    <= '0;
        end else begin
            in_bram_addr  <= in_bram_addr_next;
            in_bram_wdata <= in_bram_wdata_next;
            in_bram_we    <= in_bram_we_next;
        end
    end

    logic [7:0] out_bram_addr,  out_bram_addr_next;
    logic [8:0] out_bram_wdata, out_bram_wdata_next;
    logic       out_bram_we,    out_bram_we_next;
    logic [8:0] out_bram_rdata;

    bram #(
        .CELL_WIDTH(9),
        .CELL_COUNT(256)
     ) out_bram (
        .clk_i  (clk_i),
        .addr_i (out_bram_addr),
        .wdata_i(out_bram_wdata),
        .we_i   (out_bram_we),
        .rdata_o(out_bram_rdata)
    );

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            out_bram_addr  <= '0;
            out_bram_wdata <= '0;
            out_bram_we    <= '0;
        end else begin
            out_bram_addr  <= out_bram_addr_next;
            out_bram_wdata <= out_bram_wdata_next;
            out_bram_we    <= out_bram_we_next;
        end
    end
    
    logic       rx_confirm, rx_confirm_next;
    logic [7:0] rx_data;
    logic       rx_is_ready;

    uart_rx uart_rx0 (
        .clk_i     (clk_i),
        .rst_n_i   (rst_n_i),
        .rx_wire_i (rx_wire_i),
        .confirm_i (rx_confirm),
        .data_o    (rx_data),
        .is_ready_o(rx_is_ready)
    );

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            rx_confirm <= '0;
        end else begin
            rx_confirm <= rx_confirm_next;
        end
    end

    logic [7:0] tx_data,  tx_data_next;
    logic       tx_start, tx_start_next;
    logic       tx_busy;

    uart_tx uart_tx0 (
        .clk_i    (clk_i),
        .rst_n_i  (rst_n_i),
        .data_i   (tx_data),
        .start_i  (tx_start),
        .tx_wire_o(tx_wire_o),
        .busy_o   (tx_busy)
    );

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            tx_data <= '0;
            tx_start <= '0;
        end else begin
            tx_data <= tx_data_next;
            tx_start <= tx_start_next;
        end
    end

    logic [15:0]    calc_a, calc_a_next; 
    logic [15:0]    calc_b, calc_b_next; 
    logic           calc_in_valid, calc_in_valid_next;
    logic [8:0]     calc_res;  
    logic           calc_res_valid;

    calc_pipe calc_pipe0 (
        .clk_i  (clk_i),
        .rst_n_i(rst_n_i),
        .a_i    (calc_a),
        .b_i    (calc_b),
        .valid_i(calc_in_valid),
        .res_o  (calc_res),
        .valid_o(calc_res_valid)
    );

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            calc_a <= '0;
            calc_b <= '0;
            calc_in_valid <= '0;
        end else begin
            calc_a <= calc_a_next;
            calc_b <= calc_b_next;
            calc_in_valid <= calc_in_valid_next;
        end
    end
  

    /* ======> FSM <====== */
    typedef enum logic [2:0] {
        WAIT_DATA,
        START_CALC,
        CALC,
        STOP_CALC,
        SEND,
        WAIT_SEND
    } state_e ;

    state_e state, state_next;

    logic [8:0] tick_cnt, tick_cnt_next;    // max = 336 (332 calculation + 4 system)
                                            // Calculation: 255t (pipelined element) + 77t (one element delay)
                                            // System:
                                            //     @CALC first valid_i:         1t delay
                                            //     @CALC last out_bram_we:      1t delay
                                            //     @CALC -> @STOP_CALC:         1t delay
                                            //     @STOP_CALC timer disabling:  1t delay
    logic       tick_cnt_rst;
    logic       tick_cnt_enabled, tick_cnt_enabled_next;
    // logic       is_high_byte, is_high_byte_next;
    logic [1:0] byte_cnt, byte_cnt_next;
    logic       data_is_pushed, data_is_pushed_next;
    logic       is_high_byte, is_high_byte_next;
    logic       is_time_send, is_time_send_next;

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            state <= WAIT_DATA;  
            tick_cnt <= '0;
            tick_cnt_enabled <= '0;
            byte_cnt <= '0;
            data_is_pushed <= '0;
            is_high_byte <= '0;
            is_time_send <= '0;
        end else begin
            state <= state_next;
            tick_cnt <= tick_cnt_next;
            tick_cnt_enabled <= tick_cnt_enabled_next;
            byte_cnt <= byte_cnt_next;
            data_is_pushed <= data_is_pushed_next;
            is_high_byte <= is_high_byte_next;
            is_time_send <= is_time_send_next;
        end
    end

    always_comb begin
        if (tick_cnt_rst) begin    
            tick_cnt_next = '0;
        end else begin
            if (tick_cnt_enabled)
                tick_cnt_next = tick_cnt + 9'd1;
            else 
                tick_cnt_next = tick_cnt;
        end 
    end

    logic [15:0] in_rdata_a, in_rdata_b;
    assign in_rdata_a = in_bram_rdata[15:0];
    assign in_rdata_b = in_bram_rdata[31:16];

    assign calc_a_next = in_rdata_a;
    assign calc_b_next = in_rdata_b;
    assign out_bram_wdata_next = calc_res;

    always_comb begin
        state_next = state;
        byte_cnt_next = byte_cnt;
        tick_cnt_rst = '0;
        tick_cnt_enabled_next = tick_cnt_enabled;
        data_is_pushed_next = data_is_pushed;
        is_high_byte_next = is_high_byte;
        is_time_send_next = is_time_send;
        in_bram_addr_next = in_bram_addr;
        in_bram_wdata_next = in_bram_wdata;
        in_bram_we_next = '0;
        out_bram_addr_next = out_bram_addr;
        out_bram_we_next = '0;
        rx_confirm_next = '0;
        tx_data_next = tx_data;
        tx_start_next = '0;

        calc_in_valid_next = '0;
        
        case (state)
            WAIT_DATA: begin // Read 1024 bytes (256 words by 32 bit)
               if (rx_is_ready && ~rx_confirm) begin
                   rx_confirm_next = 1'b1;
                   byte_cnt_next = byte_cnt + 1;
                   in_bram_wdata_next = {rx_data, in_bram_wdata[31:8]};

                   if (byte_cnt == 2'd3)
                      in_bram_we_next = 1'b1;
              end

              if (in_bram_we) begin
                  in_bram_addr_next = in_bram_addr_next + 9'd1;
                  if (in_bram_addr == 8'd255)
                      state_next = START_CALC;
              end
            end

            START_CALC: begin // Wait memory reading and start the timer
                tick_cnt_rst = 1'b1;
                tick_cnt_enabled_next = 1'b1;
                data_is_pushed_next = '0;
                in_bram_addr_next = 8'd1;
                state_next = CALC; 
            end

            CALC: begin
                if (~data_is_pushed) begin              // Push data each tick into calc pipeline
                    calc_in_valid_next = 1'b1;
                    in_bram_addr_next = in_bram_addr + 8'd1;                   
                end

                if (in_bram_addr == 8'd0) begin                
                    data_is_pushed_next = 1'b1;
                    in_bram_addr_next = '0;
                end

                // Get result from pipeline
                if (calc_res_valid)
                    out_bram_we_next = 1'b1;

                if (out_bram_we) begin   
                    out_bram_addr_next = out_bram_addr + 8'd1;

                    if (out_bram_addr == 8'd255) begin
                        state_next = STOP_CALC;
                    end
                end
            end

            STOP_CALC: begin
                tick_cnt_enabled_next = '0;
                state_next = SEND;
            end

            SEND: begin
                if (~tx_busy && ~tx_start) begin
                    if (~is_time_send) begin // Data sending
                        if (~is_high_byte) begin
                            tx_data_next = out_bram_rdata[7:0];
                        end else begin
                            out_bram_addr_next = out_bram_addr + 9'd1;
                            tx_data_next = {7'b0, out_bram_rdata[8]};                        
                            if (out_bram_addr == 8'd255) 
                                is_time_send_next = 1'd1;                        
                        end
                    end else begin // Time sending
                        if (~is_high_byte) begin
                            tx_data_next = tick_cnt[7:0];
                        end else begin
                            tx_data_next = {7'b0, tick_cnt[8]};           
                            is_time_send_next = '0;
                            state_next = WAIT_SEND;
                        end                    
                    end              

                    tx_start_next = 1'd1;
                    is_high_byte_next = ~is_high_byte;
                end
            end

            WAIT_SEND: begin
               if (~tx_busy && ~tx_start)
                   state_next = WAIT_DATA;
            end

            default : begin
                
            end
        endcase
    end

endmodule
