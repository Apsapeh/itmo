/*
    ATTENTION: it was generated via Gemini AI. It's not a part of the task, for personal use only! 
*/

`timescale 1ns/1ps

module sqrt_pipe_tb;
    localparam int W       = 16;
    localparam int R_W     = W / 2;
    localparam int LATENCY = W / 2 + 1; // 9 тактов для W = 16

    logic           clk     = 1'b0;
    logic           rst_n   = 1'b0;
    logic [W-1:0]   x_i     = '0;
    logic           valid_i = 1'b0;
    wire  [R_W-1:0] res_o;
    wire            valid_o;

    sqrt_pipe #(
        .W (W)
    ) dut (
        .clk_i   (clk),
        .rst_n_i (rst_n),
        .x_i     (x_i),
        .valid_i (valid_i),
        .res_o   (res_o),
        .valid_o (valid_o)
    );

    always #5 clk = ~clk;

    logic [R_W-1:0] exp_q [$];

    function automatic logic [R_W-1:0] calc_sqrt_ref(input logic [W-1:0] val);
        int r;
        r = int'($floor($sqrt(real'(val))));
        return R_W'(r);
    endfunction

    task automatic send_vec(input logic [W-1:0] vx, input logic vv);
        @(posedge clk);
        x_i     <= vx;
        valid_i <= vv;
        if (vv) begin
            exp_q.push_back(calc_sqrt_ref(vx));
        end
    endtask

    initial begin
        $dumpfile("sqrt_pipe_tb.vcd");
        $dumpvars(0, sqrt_pipe_tb);

        // Сброс
        repeat (3) @(posedge clk);
        rst_n <= 1'b1;
        @(posedge clk);

        // 1. Граничные тесты подряд каждый такт + пропуски ("пузыри")
        send_vec(16'd0,     1'b1);
        send_vec(16'd1,     1'b1);
        send_vec(16'd8684,  1'b1); // Вектор из отчёта лаб 2 (ожидается 93)
        send_vec(16'd1234,  1'b0); // Пропуск
        send_vec(16'd32591, 1'b1); // Вектор с платы из лаб 2 (ожидается 180)
        send_vec(16'd5555,  1'b0); // Пропуск
        send_vec(16'd65535, 1'b1); // Максимум (ожидается 255)

        // 2. Полный перебор всех 65536 значений подряд с II = 1
        for (int x = 0; x < 65536; x++) begin
            send_vec(W'(x), 1'b1);
        end

        // Останавливаем подачу и ждём выхода последних результатов
        send_vec('0, 1'b0);
        repeat (LATENCY + 5) @(posedge clk);

        if (exp_q.size() != 0) begin
            $display("ERROR: остались непроверенные ответы: %0d", exp_q.size());
            $fatal(1);
        end

        $display("sqrt_pipe_tb PASSED! Checked all 65536 values + bubbles (LATENCY=%0d cycles)", LATENCY);
        $finish;
    end

    always @(posedge clk) begin
        if (rst_n && valid_o) begin
            logic [R_W-1:0] exp_val;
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
