/*
    ATTENTION: it was generated via Gemini AI. It's not a part of the task, for personal use only! 
*/

`timescale 1ns/1ps

module add_pipe_tb;
    localparam int W = 8;
    localparam int LATENCY = W + 2; // 10 тактов для W = 8

    logic         clk   = 1'b0;
    logic         rst_n = 1'b0;
    logic [W-1:0] a     = '0;
    logic [W-1:0] b     = '0;
    logic         vld_i = 1'b0;
    wire  [W:0]   res;
    wire          vld_o;

    add_pipe #(.W(W)) dut (
        .clk_i   (clk),
        .rst_n_i (rst_n),
        .a_i     (a),
        .b_i     (b),
        .valid_i (vld_i),
        .res_o   (res),
        .valid_o (vld_o)
    );

    always #5 clk = ~clk;

    // Очередь эталонных результатов для сверки потока
    logic [W:0] exp_q [$];

    initial begin
        $dumpfile("add_pipe_tb.vcd");
        $dumpvars(0, add_pipe_tb);

        // Сброс
        repeat (3) @(posedge clk);
        rst_n <= 1'b1;

        // 1. Граничные тесты подряд каждый такт (II = 1)
        send_vec(8'd0,   8'd0,   1'b1);
        send_vec(8'd40,  8'd255, 1'b1); 
        send_vec(8'd255, 8'd255, 1'b1); // Максимум 8 бит (510)

        // 2. Пропуск ("пузырь")
        send_vec(8'd123, 8'd45,  1'b0);

        // 3. Ещё 20 случайных векторов подряд
        for (int k = 0; k < 20; k++) begin
            send_vec($urandom_range(0, 255), $urandom_range(0, 255), 1'b1);
        end

        // Останавливаем подачу и ждём опустошения конвейера
        send_vec(8'd0, 8'd0, 1'b0);
        repeat (LATENCY + 5) @(posedge clk);

        if (exp_q.size() != 0)
            $display("ERROR: остались непроверенные ответы: %0d", exp_q.size());
        else
            $display("add_pipe PASSED!");

        $finish;
    end

    task automatic send_vec(input logic [W-1:0] va, input logic [W-1:0] vb, input logic vv);
        @(posedge clk);
        a     <= va;
        b     <= vb;
        vld_i <= vv;
        if (vv)
            exp_q.push_back(va + vb);
    endtask

    // Монитор выхода
    always @(posedge clk) begin
        if (rst_n && vld_o) begin
            logic [W:0] exp;
            if (exp_q.size() == 0) begin
                $display("ERROR: лишний valid_o!");
                $finish;
            end
            exp = exp_q.pop_front();
            if (res !== exp) begin
                $display("ERROR: expected=%0d, got=%0d", exp, res);
                $finish;
            end
        end
    end

endmodule
