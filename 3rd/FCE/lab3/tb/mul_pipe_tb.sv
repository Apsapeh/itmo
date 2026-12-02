/*
    ATTENTION: it was generated via Gemini AI. It's not a part of the task, for personal use only! 
*/

`timescale 1ns/1ps

module mul_pipe_tb;
    localparam int A_W     = 6;
    localparam int B_W     = 2;
    localparam int RES_W   = A_W + B_W;
    localparam int LATENCY = B_W + 1; // 1 такт на входную стадию + B_W стадий сдвига/сложения

    logic                 clk     = 1'b0;
    logic                 rst_n   = 1'b0;
    logic [A_W-1:0]       a_i     = '0;
    logic [B_W-1:0]       b_i     = '0;
    logic                 valid_i = 1'b0;
    wire  [RES_W-1:0]     res_o;
    wire                  valid_o;

    mul_pipe #(
        .A_W (A_W),
        .B_W (B_W)
    ) dut (
        .clk_i   (clk),
        .rst_n_i (rst_n),
        .a_i     (a_i),
        .b_i     (b_i),
        .valid_i (valid_i),
        .res_o   (res_o),
        .valid_o (valid_o)
    );

    // Тактовый сигнал 100 МГц (период 10 нс)
    always #5 clk = ~clk;

    // Очередь ожидаемых результатов для каждого валидного входа
    logic [RES_W-1:0] exp_q [$];

    task automatic send_vec(
        input logic [A_W-1:0] va,
        input logic [B_W-1:0] vb,
        input logic           vv
    );
        @(posedge clk);
        a_i     <= va;
        b_i     <= vb;
        valid_i <= vv;
        if (vv) begin
            exp_q.push_back(RES_W'(va) * RES_W'(vb));
        end
    endtask

    initial begin
        $dumpfile("mul_pipe_tb.vcd");
        $dumpvars(0, mul_pipe_tb);

        // Сброс
        repeat (3) @(posedge clk);
        rst_n <= 1'b1;
        @(posedge clk);

        // 1. Граничные значения подряд каждый такт (II = 1)
        send_vec('0,          '0,          1'b1);
        send_vec({A_W{1'b1}}, '0,          1'b1);
        send_vec('0,          {B_W{1'b1}}, 1'b1);
        send_vec({A_W{1'b1}}, {B_W{1'b1}}, 1'b1);

        // 2. Пропуски ("пузыри") между валидными запросами
        send_vec(6'd12, 2'd3, 1'b0);
        send_vec(6'd25, 2'd2, 1'b1);
        send_vec(6'd41, 2'd1, 1'b0);
        send_vec(6'd41, 2'd1, 1'b0);
        send_vec(6'd63, 2'd3, 1'b1);

        // 3. Непрерывный поток случайных векторов (20 штук)
        for (int i = 0; i < 20; i++) begin
            send_vec(
                $urandom_range(0, (1 << A_W) - 1),
                $urandom_range(0, (1 << B_W) - 1),
                1'b1
            );
        end

        // Завершаем подачу и ждём выхода всех оставшихся результатов
        send_vec('0, '0, 1'b0);
        repeat (LATENCY + 5) @(posedge clk);

        if (exp_q.size() != 0) begin
            $display("ERROR: остались непроверенные ответы: %0d", exp_q.size());
            $fatal(1);
        end

        $display("mul_pipe_tb PASSED! (A_W=%0d, B_W=%0d, LATENCY=%0d cycles)", A_W, B_W, LATENCY);
        $finish;
    end

    // Проверка каждого валидного выхода на фронте такта
    always @(posedge clk) begin
        if (rst_n && valid_o) begin
            logic [RES_W-1:0] exp_val;
            if (exp_q.size() == 0) begin
                $display("ERROR at %0t: неожиданный valid_o=1 при пустой очереди", $time);
                $fatal(1);
            end
            exp_val = exp_q.pop_front();
            if (res_o !== exp_val) begin
                $display("ERROR at %0t: a*b expected=%0d (0x%0h), got=%0d (0x%0h)",
                         $time, exp_val, exp_val, res_o, res_o);
                $fatal(1);
            end
        end
    end

    // Защита от зависания симуляции
    initial begin
        #100_000;
        $display("ERROR: simulation timeout");
        $fatal(1);
    end

endmodule
