module bus_slave #(
    parameter REG_AW = 3
) (  
    input   logic                   clk_i,
    input   logic                   rst_n_i,
    // bus
    input   logic   [7:0]           addr_i,
    input   logic   [31:0]          wdata_i,
    input   logic                   write_i,
    input   logic                   valid_i,
    output  logic   [31:0]          rdata_o,
    // wrapper registers
    output  logic   [REG_AW-1:0]    reg_addr_o,
    output  logic                   reg_we_o,
    output  logic   [31:0]          reg_wdata_o,
    input   logic   [31:0]          reg_rdata_i
);
    
    logic [31:0] rdata, rdata_next;
    always_ff @(posedge clk_i) begin
        if (!rst_n_i)
            rdata <= '0;
        else if (valid_i && !write_i)
            rdata <= rdata_next;
    end
   
    logic  is_aligned;
    assign is_aligned  = (addr_i[1:0] == '0);

    always_comb begin
        if (is_aligned) begin
            reg_we_o   = valid_i && write_i; 
            rdata_next = reg_rdata_i;
        end else begin
            reg_we_o   = '0;
            rdata_next = '0;
        end
    end

    assign reg_addr_o  = addr_i[REG_AW+1:2];
    assign reg_wdata_o = wdata_i;
    assign rdata_o = rdata;

endmodule
