module calc_pipe_wrapper (  
    input   logic               clk_i,
    input   logic               rst_n_i,
    input   logic   [7:0]       addr_i,
    input   logic   [31:0]      wdata_i,
    input   logic               write_i,
    input   logic               valid_i,
    output  logic   [31:0]      rdata_o
);
    
endmodule
