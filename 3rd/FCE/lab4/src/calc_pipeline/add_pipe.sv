module add_pipe #( 
    parameter int W = 8
) (
    input   logic                   clk_i,
    input   logic                   rst_n_i, 
    input   logic   [W-1:0]         a_i,
    input   logic   [W-1:0]         b_i,
    input   logic                   valid_i,
    output  logic   [W:0]           res_o,
    output  logic                   valid_o
);

    logic [W-1:0] a_p     [0:W+1];
    logic [W-1:0] b_p     [0:W+1];
    logic         c_p     [0:W+1];
    logic [W:0]   res_p   [0:W+1];
    logic         valid_p [0:W+1];

    // Stage 0: put input to the pipeline
    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            a_p[0] <= '0;
            b_p[0] <= '0;
            c_p[0] <= '0;
            res_p[0] <= '0;
            valid_p[0] <= '0;
        end else begin
            a_p[0] <= a_i;
            b_p[0] <= b_i;
            c_p[0] <= '0;
            res_p[0] <= '0;
            valid_p[0] <= valid_i; 
        end
    end

    // Caluclation W+1 times
    genvar i;
    generate
    for (i = 0; i < W + 1; ++i) begin: gen_comp_stage
        logic fa_s, fa_c;

        full_adder full_adder (
            .a_i(a_p[i][0]),
            .b_i(b_p[i][0]),
            .c_i(c_p[i]),
            .s_o(fa_s),
            .c_o(fa_c)
        );

        always_ff @(posedge clk_i) begin
            if (~rst_n_i) begin
                a_p[i+1] <= '0;
                b_p[i+1] <= '0;
                c_p[i+1] <= '0;
                res_p[i+1] <= '0;
                valid_p[i+1] <= '0;
            end else begin
                a_p[i+1] <= a_p[i] >> 1;
                b_p[i+1] <= b_p[i] >> 1;
                c_p[i+1] <= fa_c;
                res_p[i+1] <= {fa_s, res_p[i][W:1]};
                valid_p[i+1] <= valid_p[i]; 
            end            
        end
        
    end
    endgenerate
    
    assign res_o = res_p[W+1];
    assign valid_o = valid_p[W+1];

endmodule
