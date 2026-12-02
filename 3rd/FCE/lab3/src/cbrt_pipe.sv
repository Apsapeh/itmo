module cbrt_pipe (
    input  logic        clk_i,
    input  logic        rst_n_i,
    input  logic [15:0] x_i,
    input  logic        valid_i,
    output logic [5:0]  res_o,
    output logic        valid_o
);

    localparam int STAGES   = 6;
    localparam int MUL1_BW  = 2;
    localparam int MUL2_BW  = 6;
    localparam int MUL1_LAT = MUL1_BW + 1; 
    localparam int MUL2_LAT = MUL2_BW + 1; 

    logic [15:0] x_c     [0:STAGES];
    logic [5:0]  y_c     [0:STAGES];
    logic        valid_c [0:STAGES];

    // Stage 0: put input to the pipeline
    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            x_c[0]     <= 16'd0;
            y_c[0]     <= 6'd0;
            valid_c[0] <= 1'b0;
        end else begin
            x_c[0]     <= x_i;
            y_c[0]     <= 6'd0;
            valid_c[0] <= valid_i;
        end
    end

    genvar k;
    generate
        for (k = 0; k < STAGES; ++k) begin : gen_cbrt_stage
            localparam int S_SHIFT = 15 - 3 * k;

            logic [5:0] y_sh;
            logic [5:0] y_sh_inc;
            assign y_sh     = y_c[k] << 1;
            assign y_sh_inc = y_sh | 6'd1;

            // Step P1: p1 = 3 * y_sh
            wire [7:0] mul1_res;
            wire       mul1_vld;

            mul_pipe #(
                .A_W (6),
                .B_W (MUL1_BW)
            ) u_mul1 (
                .clk_i   (clk_i),
                .rst_n_i (rst_n_i),
                .a_i     (y_sh),
                .b_i     (2'd3),
                .valid_i (valid_c[k]),
                .res_o   (mul1_res),
                .valid_o (mul1_vld)
            );

            // History of x, y_sh and y_sh_inc while the p1 multiplier is computing. Or
            // delay in other words.
            // So, at the start of the mutliplier cycle we put data which it works into queue.
            // Each tick we push it forward in delay queue.
            // And at the end of the cycle we take this data
            logic [15:0] x_d1        [0:MUL1_LAT-1];
            logic [5:0]  y_sh_d1     [0:MUL1_LAT-1];
            logic [5:0]  y_sh_inc_d1 [0:MUL1_LAT-1];

            always_ff @(posedge clk_i) begin
                if (~rst_n_i) begin
                    for (int d = 0; d < MUL1_LAT; d++) begin
                        x_d1[d]        <= 16'd0;
                        y_sh_d1[d]     <= 6'd0;
                        y_sh_inc_d1[d] <= 6'd0;
                    end
                end else begin
                    x_d1[0]        <= x_c[k];
                    y_sh_d1[0]     <= y_sh;
                    y_sh_inc_d1[0] <= y_sh_inc;
                    for (int d = 1; d < MUL1_LAT; d++) begin
                        x_d1[d]        <= x_d1[d-1];
                        y_sh_d1[d]     <= y_sh_d1[d-1];
                        y_sh_inc_d1[d] <= y_sh_inc_d1[d-1];
                    end
                end
            end

            // Step P2: p2 = p1 * y_sh_inc
            wire [12:0] mul2_res;
            wire        mul2_vld;

            mul_pipe #(
                .A_W (7),
                .B_W (MUL2_BW)
            ) u_mul2 (
                .clk_i   (clk_i),
                .rst_n_i (rst_n_i),
                .a_i     (mul1_res[6:0]),
                .b_i     (y_sh_inc_d1[MUL1_LAT-1]),
                .valid_i (mul1_vld),
                .res_o   (mul2_res),
                .valid_o (mul2_vld)
            );

            // Delay of x, y_sh and y_sh_inc while the p2 multiplier is computing.
            // Same as prev queue delay
            logic [15:0] x_d2        [0:MUL2_LAT-1];
            logic [5:0]  y_sh_d2     [0:MUL2_LAT-1];
            logic [5:0]  y_sh_inc_d2 [0:MUL2_LAT-1];

            always_ff @(posedge clk_i) begin
                if (~rst_n_i) begin
                    for (int d = 0; d < MUL2_LAT; d++) begin
                        x_d2[d]        <= 16'd0;
                        y_sh_d2[d]     <= 6'd0;
                        y_sh_inc_d2[d] <= 6'd0;
                    end
                end else begin
                    x_d2[0]        <= x_d1[MUL1_LAT-1];
                    y_sh_d2[0]     <= y_sh_d1[MUL1_LAT-1];
                    y_sh_inc_d2[0] <= y_sh_inc_d1[MUL1_LAT-1];
                    for (int d = 1; d < MUL2_LAT; d++) begin
                        x_d2[d]        <= x_d2[d-1];
                        y_sh_d2[d]     <= y_sh_d2[d-1];
                        y_sh_inc_d2[d] <= y_sh_inc_d2[d-1];
                    end
                end
            end

            // Calculation
            logic [16:0] b;
            logic [15:0] b_lo;
            assign b    = {4'd0, mul2_res | 13'd1} << S_SHIFT; // p2 << s
            assign b_lo = b[15:0];

            always_ff @(posedge clk_i) begin
                if (~rst_n_i) begin
                    x_c[k+1]     <= 16'd0;
                    y_c[k+1]     <= 6'd0;
                    valid_c[k+1] <= 1'b0;
                end else begin
                    if ({1'b0, x_d2[MUL2_LAT-1]} >= b) begin
                        x_c[k+1] <= x_d2[MUL2_LAT-1] - b_lo;
                        y_c[k+1] <= y_sh_inc_d2[MUL2_LAT-1];
                    end else begin
                        x_c[k+1] <= x_d2[MUL2_LAT-1];
                        y_c[k+1] <= y_sh_d2[MUL2_LAT-1];
                    end
                    valid_c[k+1] <= mul2_vld;
                end
            end
        end
    endgenerate

    assign res_o   = y_c[STAGES];
    assign valid_o = valid_c[STAGES];

endmodule
