`timescale 1ns/1ps

module calc_pipe_tb;

    localparam LAT = 77; // 67 (cbrt) + 10 (add)

    logic clk = 1'b0;
    logic rst_n = 1'b1;

    logic [15:0] a = 0;
    logic [15:0] b = 0;
    logic valid_i = 1'd0;

    wire [8:0] res;
    wire valid_o;

    calc_pipe dut (
        .clk_i   (clk),
        .rst_n_i (rst_n),
        .a_i     (a),
        .b_i     (b),
        .valid_i (valid_i),
        .res_o   (res),
        .valid_o (valid_o)
    );

    // Iverilog output for gtkwave
    initial begin
        $dumpfile("calc_pipe_tb.vcd");
        $dumpvars(0, calc_pipe_tb);
    end

    // Clock with freq (100 MHz)
    initial begin
        forever begin
            #5 clk = ~clk;
        end
    end

    logic [8:0] exp_q [$];

    function automatic logic [8:0] calc_ref(input logic [15:0] va, input logic [15:0] vb);
        int ca, sb;
        ca = int'($floor(real'(va) ** (1.0 / 3.0) + 1.0e-9));
        sb = int'($floor($sqrt(real'(vb))));
        return 9'(ca + sb);
    endfunction

    task automatic send_vec(input logic [15:0] va, input logic [15:0] vb, input logic vv);
        @(posedge clk);
        a     <= va;
        b     <= vb;
        valid_i <= vv;
        if (vv)
            exp_q.push_back(calc_ref(va, vb));
    endtask

    initial begin
        rst_n = 1'b0;
        @(posedge clk);
        #1;
        rst_n = 1'b1;

        // Edge cases
        send_vec(16'd0,     16'd0,     1'b1);
        send_vec(16'd1,     16'd1,     1'b1);
        send_vec(16'd65535, 16'd65535, 1'b1);

        // Bubbles 
        send_vec(16'd1234,  16'd5678,  1'b0);
        send_vec(16'd27,    16'd100,   1'b1); 
        send_vec(16'd9999,  16'd9999,  1'b0);
        send_vec(16'd8888,  16'd8888,  1'b0);
        send_vec(16'd1000,  16'd10000, 1'b1); 

        for (int i = 0; i < 1000; i++) begin
            send_vec($urandom_range(0, 65535), $urandom_range(0, 65535), 1'b1);
        end

        send_vec(16'd0, 16'd0, 1'b0);
        repeat (LAT + 1) @(posedge clk);

        if (exp_q.size() != 0) begin
            $display("ERROR: left unchecked results: %0d", exp_q.size());
            $fatal(1);
        end

        $display("calc_pipe_tb PASSED!");
        $finish;
    end

    always @(posedge clk) begin
        if (rst_n && valid_o) begin
            logic [8:0] exp;
            if (exp_q.size() == 0) begin
                $display("ERROR: unexpected valid_o!");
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
