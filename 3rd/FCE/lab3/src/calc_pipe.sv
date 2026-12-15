module calc_pipe (
    input  logic        clk_i,
    input  logic        rst_n_i,
    input  logic [15:0] a_i,
    input  logic [15:0] b_i,
    input  logic        valid_i,
    output logic [8:0]  res_o,
    output logic        valid_o
);
    localparam int CBRT_LAT = 67;
    localparam int SQRT_LAT = 9;
    localparam int DIFF_LAT = CBRT_LAT - SQRT_LAT;

    wire [5:0] cbrt_res;
    wire       cbrt_vld;

    cbrt_pipe u_cbrt (
        .clk_i   (clk_i),
        .rst_n_i (rst_n_i),
        .x_i     (a_i),
        .valid_i (valid_i),
        .res_o   (cbrt_res),
        .valid_o (cbrt_vld)
    );

    wire [7:0] sqrt_res;
    wire       sqrt_vld;

    sqrt_pipe #(
        .W (16)
    ) u_sqrt (
        .clk_i   (clk_i),
        .rst_n_i (rst_n_i),
        .x_i     (b_i),
        .valid_i (valid_i),
        .res_o   (sqrt_res),
        .valid_o (sqrt_vld)
    );

    logic [7:0] sqrt_d     [0:DIFF_LAT-1];
    logic       sqrt_vld_d [0:DIFF_LAT-1];

    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            for (int d = 0; d < DIFF_LAT; ++d) begin
                sqrt_d[d]     <= '0;
                sqrt_vld_d[d] <= '0;
            end
        end else begin
            sqrt_d[0]     <= sqrt_res;
            sqrt_vld_d[0] <= sqrt_vld;
           for (int d = 1; d < DIFF_LAT; ++d) begin
                sqrt_d[d]     <= sqrt_d[d-1];
                sqrt_vld_d[d] <= sqrt_vld_d[d-1];
            end 
        end
    end

    wire [7:0] add_a_in;
    wire [7:0] add_b_in;
    wire       add_vld_in;
    wire [8:0] add_res;
    wire       add_vld; 

    assign add_a_in   = {2'b00, cbrt_res};
    assign add_b_in   = sqrt_d[DIFF_LAT-1];
    assign add_vld_in = cbrt_vld & sqrt_vld_d[DIFF_LAT-1];

    add_pipe #(
        .W (8)
    ) u_add (
        .clk_i   (clk_i),
        .rst_n_i (rst_n_i),
        .a_i     (add_a_in),
        .b_i     (add_b_in),
        .valid_i (add_vld_in),
        .res_o   (add_res),
        .valid_o (add_vld)
    );

    assign res_o = add_res;
    assign valid_o = add_vld;

endmodule
