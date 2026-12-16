module bram #(
    parameter CELL_WIDTH = 8,
    parameter CELL_COUNT = 128
) (
    input  logic                             clk_i,
    input  logic [$clog2(CELL_COUNT)-1:0]    addr_i,
    input  logic [CELL_WIDTH-1:0]            wdata_i,
    input  logic                             we_i,   // 1 - write, 0 - read
    output logic [CELL_WIDTH-1:0]            rdata_o
);
    
    logic [CELL_WIDTH-1:0] memory [0:CELL_COUNT-1];

    always_ff @(posedge clk_i) begin
        if (we_i) begin
            memory[addr_i] <= wdata_i;
            rdata_o <= wdata_i;
        end else begin
            rdata_o <= memory[addr_i];
        end
    end
endmodule
