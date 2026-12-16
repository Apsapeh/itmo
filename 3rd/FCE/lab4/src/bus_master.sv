module bus_master (  
    input   logic               clk_i,
    input   logic               rst_n_i,
    // transaction request
    input   logic               req_i,
    input   logic               req_write_i,
    input   logic   [7:0]       req_addr_i,
    input   logic   [31:0]      req_wdata_i,
    output  logic               req_is_ready_o,
    output  logic               req_is_done_o,
    output  logic   [31:0]      req_rdata_o,
    // bus
    output  logic   [7:0]       addr_o,
    output  logic   [31:0]      wdata_o,
    output  logic               write_o,
    output  logic               valid_o,
    input   logic   [31:0]      rdata_i
);
    typedef enum logic [1:0] {
        IDLE,
        REQ,        // T1: valid = 1, addr/wdata on the bus
        WAIT        // T2: valid = 0, slave commits the transaction
    } state_e;
    // write: IDLE -> REQ -> IDLE            (2 cycles)
    // read:  IDLE -> REQ -> WAIT -> IDLE    (3 cycles, rdata is taken in WAIT)

    state_e state, state_next;

    /* ====> Registers <==== */
    logic [7:0]  addr,  addr_next;
    logic [31:0] wdata, wdata_next;
    logic        write, write_next;
    logic        valid, valid_next;
    logic [31:0] rdata, rdata_next;
    logic        done,  done_next;

    assign addr_o         = addr;
    assign wdata_o        = wdata;
    assign write_o        = write;
    assign valid_o        = valid;
    assign req_rdata_o    = rdata;
    assign req_is_done_o  = done;
    assign req_is_ready_o = (state == IDLE);

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            state <= IDLE;
            addr  <= '0;
            wdata <= '0;
            write <= '0;
            valid <= '0;
            rdata <= '0;
            done  <= '0;
        end else begin
            state <= state_next;
            addr  <= addr_next;
            wdata <= wdata_next;
            write <= write_next;
            valid <= valid_next;
            rdata <= rdata_next;
            done  <= done_next;
        end
    end

    always_comb begin
        state_next = state;
        addr_next  = addr;
        wdata_next = wdata;
        write_next = write;
        valid_next = '0;
        rdata_next = rdata;
        done_next  = '0;

        case (state)
            IDLE: begin
                if (req_i) begin
                    addr_next  = req_addr_i;
                    wdata_next = req_wdata_i;
                    write_next = req_write_i;
                    valid_next = 1'b1;
                    state_next = REQ;
                end
            end

            REQ: begin
                if (write) begin                // write ends on the T2 edge: 2 cycles
                    done_next  = 1'b1;
                    state_next = IDLE;
                end else begin
                    state_next = WAIT;          // read needs T3 to get rdata: 3 cycles
                end
            end

            WAIT: begin                         // T3: read data is latched by now
                rdata_next = rdata_i;
                done_next  = 1'b1;
                state_next = IDLE;
            end

            default: state_next = IDLE;
        endcase
    end
    
endmodule