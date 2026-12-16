module bus_interconnect #(
    parameter N_DEV = 3
) (  
    input   logic               clk_i,
    input   logic               rst_n_i,
    // master
    input   logic   [7:0]       addr_i,
    input   logic   [31:0]      wdata_i,
    input   logic               write_i,
    input   logic               valid_i,
    output  logic   [31:0]      rdata_o,
    // devices
    output  logic   [7:0]       dev_addr_o,
    output  logic   [31:0]      dev_wdata_o,
    output  logic               dev_write_o,
    output  logic   [N_DEV-1:0] dev_valid_o,
    input   logic   [N_DEV-1:0][31:0] dev_rdata_i
);

    /* ===> Interconnect <=== */
    logic [7:0] dev_idx;
    assign dev_idx = addr_i[7:5];           // 0x00..0x1F - dev 0, 0x20..0x3F - dev 1, ...

    always_comb begin
        dev_valid_o = '0;
        rdata_o     = '0;

        if (dev_idx < N_DEV) begin          // non-existent address: read returns 0
            dev_valid_o[dev_idx] = valid_i;
            rdata_o = dev_rdata_i[dev_idx];
        end
    end

    assign dev_addr_o  = addr_i;
    assign dev_wdata_o = wdata_i;
    assign dev_write_o = write_i;

endmodule