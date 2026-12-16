module top (
    input  logic clk_i,
    input  logic rst_n_i,
    input  logic rx_wire_i,
    output logic tx_wire_o
);
    // PC <-> FPGA protocol:
    //   write:  0x01 ADDR D0 D1 D2 D3   (6 bytes, no answer)
    //   read:   0x02 ADDR               (2 bytes, answer: D0 D1 D2 D3, little-endian)
    localparam logic [7:0] CMD_WRITE = 8'h01;
    localparam logic [7:0] CMD_READ  = 8'h02;

    /* ======> Devices <====== */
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

    logic               req;
    logic               req_write;
    logic   [7:0]       req_addr;
    logic   [31:0]      req_wdata;
    logic               req_is_ready;
    logic               req_is_done;
    logic   [31:0]      req_rdata;

    bus bus0 (
        .clk_i         (clk_i),
        .rst_n_i       (rst_n_i),
        .req_i         (req),
        .req_write_i   (req_write),
        .req_addr_i    (req_addr),
        .req_wdata_i   (req_wdata),
        .req_is_ready_o(req_is_ready),
        .req_is_done_o (req_is_done),
        .req_rdata_o   (req_rdata)
    );

    /* ======> FSM <====== */
    typedef enum logic [3:0] {
        WAIT_CMD,       // waiting for the command byte
        WAIT_WADDR,     // write: waiting for the address byte
        WAIT_WDATA,     // write: receiving 4 data bytes
        WAIT_RADDR,     // read: waiting for the address byte
        REQ_W,          // one cycle request to the bus
        REQ_R,
        WAIT_WDONE,     // waiting while a slave commits the write
        WAIT_RDONE,     // waiting while a slave returns the read data
        SEND,           // sending 4 bytes of the read data
        WAIT_SEND
    } state_e;

    state_e state, state_next;

    /* ====> Registers <==== */
    logic [7:0]  addr,      addr_next;
    logic [31:0] wdata,     wdata_next;
    logic [31:0] rdata,     rdata_next;
    logic [1:0]  byte_cnt,  byte_cnt_next;

    assign req       = (state == REQ_W) || (state == REQ_R);
    assign req_write = (state == REQ_W);
    assign req_addr  = addr;
    assign req_wdata = wdata;

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            state    <= WAIT_CMD;
            addr     <= '0;
            wdata    <= '0;
            rdata    <= '0;
            byte_cnt <= '0;
        end else begin
            state    <= state_next;
            addr     <= addr_next;
            wdata    <= wdata_next;
            rdata    <= rdata_next;
            byte_cnt <= byte_cnt_next;
        end
    end

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            rx_confirm <= '0;
        end else begin
            rx_confirm <= rx_confirm_next;
        end
    end

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            tx_data  <= '0;
            tx_start <= '0;
        end else begin
            tx_data  <= tx_data_next;
            tx_start <= tx_start_next;
        end
    end

    always_comb begin
        state_next      = state;
        addr_next       = addr;
        wdata_next      = wdata;
        rdata_next      = rdata;
        byte_cnt_next   = byte_cnt;

        rx_confirm_next = '0;
        tx_data_next    = tx_data;
        tx_start_next   = '0;

        case (state)
            WAIT_CMD: begin
                if (rx_is_ready && ~rx_confirm) begin
                    rx_confirm_next = 1'b1;
                    byte_cnt_next   = '0;

                    case (rx_data)
                        CMD_WRITE: state_next = WAIT_WADDR;
                        CMD_READ:  state_next = WAIT_RADDR;
                        default:   ;               
                    endcase
                end
            end

            WAIT_WADDR: begin
                if (rx_is_ready && ~rx_confirm) begin
                    rx_confirm_next = 1'b1;
                    addr_next       = rx_data;
                    wdata_next      = '0;
                    state_next      = WAIT_WDATA;
                end
            end

            WAIT_WDATA: begin
                if (rx_is_ready && ~rx_confirm) begin
                    rx_confirm_next = 1'b1;
                    wdata_next      = {rx_data, wdata[31:8]};
                    byte_cnt_next   = byte_cnt + 2'd1;

                    if (byte_cnt == 2'd3)
                        state_next = REQ_W;
                end
            end

            WAIT_RADDR: begin
                if (rx_is_ready && ~rx_confirm) begin
                    rx_confirm_next = 1'b1;
                    addr_next       = rx_data;
                    state_next      = REQ_R;
                end
            end

            REQ_W: begin
                if (req_is_ready)
                    state_next = WAIT_WDONE;
            end

            REQ_R: begin
                if (req_is_ready)
                    state_next = WAIT_RDONE;
            end

            WAIT_WDONE: begin
                if (req_is_done)
                    state_next = WAIT_CMD;
            end

            WAIT_RDONE: begin
                if (req_is_done) begin
                    rdata_next    = req_rdata;
                    byte_cnt_next = '0;
                    state_next    = SEND;
                end
            end

            SEND: begin
                if (~tx_busy && ~tx_start) begin
                    case (byte_cnt)
                        2'd0:    tx_data_next = rdata[7:0];
                        2'd1:    tx_data_next = rdata[15:8];
                        2'd2:    tx_data_next = rdata[23:16];
                        default: tx_data_next = rdata[31:24];
                    endcase

                    byte_cnt_next = byte_cnt + 2'd1;
                    tx_start_next = 1'b1;

                    if (byte_cnt == 2'd3)
                        state_next = WAIT_SEND;
                end
            end

            WAIT_SEND: begin
                if (~tx_busy && ~tx_start)
                    state_next = WAIT_CMD;
            end

            default: state_next = WAIT_CMD;
        endcase
    end

endmodule
