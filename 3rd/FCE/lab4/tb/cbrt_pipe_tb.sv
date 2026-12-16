/*
    ATTENTION: it was generated via Gemini AI. It's not a part of the task, for personal use only! 
*/


`timescale 1ns/1ps

module cbrt_pipe_tb;
    localparam int LATENCY = 67; // 1 + 6 * (3 + 7 + 1)

    logic        clk     = 1'b0;
    logic        rst_n   = 1'b0;
    logic [15:0] x_i     = 16'd0;
    logic        valid_i = 1'b0;
    wire  [5:0]  res_o;
    wire         valid_o;

    cbrt_pipe dut (
        .clk_i   (clk),
        .rst_n_i (rst_n),
        .x_i     (x_i),
        .valid_i (valid_i),
        .res_o   (res_o),
        .valid_o (valid_o)
    );

    always #5 clk = ~clk;

    logic [5:0] exp_q [$];

    function automatic logic [5:0] calc_cbrt_ref(input logic [15:0] val);
        int r;
        r = int'($floor(real'(val) ** (1.0 / 3.0) + 1.0e-9));
        return 6'(r);
    endfunction

    task automatic send_vec(input logic [15:0] vx, input logic vv);
        @(posedge clk);
        x_i     <= vx;
        valid_i <= vv;
        if (vv) begin
            exp_q.push_back(calc_cbrt_ref(vx));
        end
    endtask

    initial begin
        $dumpfile("cbrt_pipe_tb.vcd");
        $dumpvars(0, cbrt_pipe_tb);

        repeat (3) @(posedge clk);
        rst_n <= 1'b1;
        @(posedge clk);

        // 2. Полный перебор всех 65536 значений подряд с II = 1
        for (int x = 0; x < 65536; x++) begin
            send_vec(16'(x), 1'b1);
        end

        send_vec(16'd0, 1'b0);
        repeat (LATENCY + 5) @(posedge clk);

        if (exp_q.size() != 0) begin
            $display("ERROR: остались непроверенные ответы: %0d", exp_q.size());
            $fatal(1);
        end

        $display("cbrt_pipe_tb PASSED! Checked all 65536 values + bubbles (LATENCY=%0d cycles)", LATENCY);
        $finish;
    end

    always @(posedge clk) begin
        if (rst_n && valid_o) begin
            logic [5:0] exp_val;
            if (exp_q.size() == 0) begin
                $display("ERROR at %0t: неожиданный valid_o=1 при пустой очереди", $time);
                $fatal(1);
            end
            exp_val = exp_q.pop_front();
            if (res_o !== exp_val) begin
                $display("ERROR at %0t: expected=%0d, got=%0d", $time, exp_val, res_o);
                $fatal(1);
            end
        end
    end

    initial begin
        #2_000_000;
        $display("ERROR: simulation timeout");
        $fatal(1);
    end

endmodule
