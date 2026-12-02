module sqrt_pipe #( 
    parameter int W = 16
) (
    input   logic                   clk_i,
    input   logic                   rst_n_i, 
    input   logic   [W-1:0]         x_i,
    input   logic                   valid_i,
    output  logic   [W/2-1:0]       res_o,
    output  logic                   valid_o
);
    
    localparam int R_W    = W / 2;
    localparam int STAGES = W / 2;

    logic [W-1:0] x_p     [0:STAGES];
    logic [W-1:0] y_p     [0:STAGES];
    logic         valid_p [0:STAGES];

    // Stage 0: put input to the pipeline
    always_ff @(posedge clk_i) begin
        if (~rst_n_i) begin
            x_p[0]     <= '0;
            y_p[0]     <= '0;
            valid_p[0] <= 1'b0;
        end else begin
            x_p[0]     <= x_i;
            y_p[0]     <= '0;
            valid_p[0] <= valid_i;
        end
    end

    genvar i;
    generate
        for (i = 0; i < STAGES; ++i) begin : gen_sqrt_stage
            localparam logic [W-1:0] MASK = W'(1) << (W - 2 - 2 * i);

            logic [W-1:0] b;
            logic [W-1:0] x_next;
            logic [W-1:0] y_next;

            always_comb begin
                b = y_p[i] | MASK;
                if (x_p[i] >= b) begin
                    x_next = x_p[i] - b;
                    y_next = (y_p[i] >> 1) | MASK;
                end else begin
                    x_next = x_p[i];
                    y_next = (y_p[i] >> 1);
                end
            end

            always_ff @(posedge clk_i) begin
                if (~rst_n_i) begin
                    x_p[i+1]     <= '0;
                    y_p[i+1]     <= '0;
                    valid_p[i+1] <= 1'b0;
                end else begin
                    x_p[i+1]     <= x_next;
                    y_p[i+1]     <= y_next;
                    valid_p[i+1] <= valid_p[i];
                end
            end
        end
    endgenerate

    assign res_o = y_p[STAGES][R_W-1:0];
    assign valid_o = valid_p[STAGES];
endmodule
