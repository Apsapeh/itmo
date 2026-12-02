module mul_pipe #( 
    parameter int A_W = 6,
    parameter int B_W = 2
) (
    input   logic                   clk_i,
    input   logic                   rst_n_i, 
    input   logic   [A_W-1:0]       a_i,
    input   logic   [B_W-1:0]       b_i,
    input   logic                   valid_i,
    output  logic   [A_W+B_W-1:0]   res_o,
    output  logic                   valid_o
);
   
    logic   [A_W+B_W-1:0]   a_p     [0:B_W];                // Left shift each tick, like a[bit_cnt]
    logic   [B_W-1:0]       b_p     [0:B_W];                // Right shift each tick, like b[bit_cnt]
    logic   [A_W+B_W-1:0]   res_p   [0:B_W];
    logic                   valid_p [0:B_W];

    // Stage 0: put input to the pipeline
    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            a_p[0] <= '0;
            b_p[0] <= '0;
            res_p[0] <= '0;
            valid_p[0] <= '0;
        end else begin
            a_p[0] <= {B_W'(0), a_i};
            b_p[0] <= b_i;
            res_p[0] <= '0;
            valid_p[0] <= valid_i; 
        end
    end

    // Caluclation B_W times
    genvar i;
    generate
        for (i = 0; i < B_W; ++i) begin: gen_comp_stage
            logic [A_W+B_W-1:0] res_next;
            always_comb begin
                if (b_p[i][0])
                    res_next = res_p[i] + a_p[i];
                else
                    res_next = res_p[i];
            end

            always_ff @(posedge clk_i) begin
                if (~rst_n_i) begin
                    a_p[i+1] <= '0;
                    b_p[i+1] <= '0;
                    res_p[i+1] <= '0;
                    valid_p[i+1] <= '0;
                end else begin
                    a_p[i+1] <= a_p[i] << 1;
                    b_p[i+1] <= b_p[i] >> 1;
                    res_p[i+1] <= res_next;
                    valid_p[i+1] <= valid_p[i];                    
                end
            end
        end
    endgenerate

    assign res_o = res_p[B_W];
    assign valid_o = valid_p[B_W];
endmodule

