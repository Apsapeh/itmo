`timescale 1ns/1ps

module bus_tb;

    /* ====> Register map <==== */
    // lab 1 (mux), 0x00..0x1F
    localparam logic [7:0] MUX_CTRL   = 8'h00;
    localparam logic [7:0] MUX_A      = 8'h04;
    localparam logic [7:0] MUX_B      = 8'h08;
    localparam logic [7:0] MUX_SEL    = 8'h0C;
    localparam logic [7:0] MUX_RESULT = 8'h10;

    // lab 2 (calc), 0x20..0x3F
    localparam logic [7:0] CALC_CTRL   = 8'h20;
    localparam logic [7:0] CALC_STATUS = 8'h24;
    localparam logic [7:0] CALC_A      = 8'h28;
    localparam logic [7:0] CALC_B      = 8'h2C;
    localparam logic [7:0] CALC_RESULT = 8'h30;

    // lab 3 (calc_pipe), 0x40..0x5F
    localparam logic [7:0] PIPE_CTRL   = 8'h40;
    localparam logic [7:0] PIPE_STATUS = 8'h44;
    localparam logic [7:0] PIPE_A      = 8'h48;
    localparam logic [7:0] PIPE_B      = 8'h4C;
    localparam logic [7:0] PIPE_RESULT = 8'h50;

    /* ====> Test vectors <==== */
    localparam N_VEC = 12;

    logic [15:0] tv_a[N_VEC];
    logic [15:0] tv_b[N_VEC];
    logic        tv_sel[N_VEC];

    task automatic init_vectors();
        tv_a[0]  = 16'd0;      tv_b[0]  = 16'd0;      tv_sel[0]  = 1'b0;
        tv_a[1]  = 16'd1;      tv_b[1]  = 16'd1;      tv_sel[1]  = 1'b1;
        tv_a[2]  = 16'd27;     tv_b[2]  = 16'd100;    tv_sel[2]  = 1'b0;
        tv_a[3]  = 16'd64;     tv_b[3]  = 16'd256;    tv_sel[3]  = 1'b1;
        tv_a[4]  = 16'd100;    tv_b[4]  = 16'd10000;  tv_sel[4]  = 1'b0;
        tv_a[5]  = 16'd1000;   tv_b[5]  = 16'd65535;  tv_sel[5]  = 1'b1;
        tv_a[6]  = 16'd4096;   tv_b[6]  = 16'd49;     tv_sel[6]  = 1'b0;
        tv_a[7]  = 16'd32768;  tv_b[7]  = 16'd20164;  tv_sel[7]  = 1'b1;
        tv_a[8]  = 16'd65535;  tv_b[8]  = 16'd65025;  tv_sel[8]  = 1'b0;
        tv_a[9]  = 16'd12345;  tv_b[9]  = 16'd54321;  tv_sel[9]  = 1'b1;
        tv_a[10] = 16'd7;      tv_b[10] = 16'd9;      tv_sel[10] = 1'b0;
        tv_a[11] = 16'd200;    tv_b[11] = 16'd300;    tv_sel[11] = 1'b1;
    endtask

    logic clk   = 1'b0;
    logic rst_n = 1'b1;

    logic        req_v   = 1'b0;
    logic        wr_v    = 1'b0;
    logic [7:0]  addr_v  = '0;
    logic [31:0] wdata_v = '0;
    wire         ready;
    wire         done;
    wire  [31:0] rdata;

    bus dut (
        .clk_i         (clk),
        .rst_n_i       (rst_n),
        .req_i         (req_v),
        .req_write_i   (wr_v),
        .req_addr_i    (addr_v),
        .req_wdata_i   (wdata_v),
        .req_is_ready_o(ready),
        .req_is_done_o (done),
        .req_rdata_o   (rdata)
    );

    // Iverilog output for gtkwave
    initial begin
        $dumpfile("bus_tb.vcd");
        $dumpvars(0, bus_tb);
    end

    // Clock with freq (100 MHz)
    initial begin
        forever begin
            #5 clk = ~clk;
        end
    end

    /* ====> Reference model <==== */
    function automatic logic [8:0] ref_calc(input logic [15:0] va, input logic [15:0] vb);
        int ca, sb;
        ca = int'($floor(real'(va) ** (1.0 / 3.0) + 1.0e-9));
        sb = int'($floor($sqrt(real'(vb))));
        return 9'(ca + sb);
    endfunction

    /* ====> Bus transactions <==== */
    task automatic xact(input logic wr, input logic [7:0] a, input logic [31:0] d, output logic [31:0] res);
        @(negedge clk);
        if (ready !== 1'b1) begin
            $display("ERROR: master is not ready before the transaction");
            $fatal(1);
        end
        req_v   = 1'b1;
        wr_v    = wr;
        addr_v  = a;
        wdata_v = d;
        @(negedge clk);
        req_v = 1'b0;
        wait (done === 1'b1);
        @(negedge clk);
        res = rdata;
    endtask

    task automatic dev_write(input logic [7:0] a, input logic [31:0] d);
        logic [31:0] unused;
        xact(1'b1, a, d, unused);
    endtask

    task automatic dev_read(input logic [7:0] a, output logic [31:0] d);
        xact(1'b0, a, 32'd0, d);
    endtask

    // is_done is sticky, so wait for STATUS[0]
    task automatic dev_wait_done(input logic [7:0] status_addr);
        logic [31:0] st;
        int          guard;
        guard = 0;
        do begin
            dev_read(status_addr, st);
            guard++;
            if (guard > 1000) begin
                $display("ERROR: timeout while waiting is_done (0x%02h)", status_addr);
                $fatal(1);
            end
        end while (st[0] !== 1'b1);
    endtask

    /* ====> Checks <==== */
    int errors = 0;

    task automatic check32(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            $display("    ERROR: %s expected=0x%08h got=0x%08h", name, exp, got);
            errors++;
        end
    endtask

    /* ====> Devices <==== */
    task automatic test_mux();
        logic [31:0] d;
        logic [15:0] exp;
        $display("== lab 1: mux (0x00) ==");
        for (int i = 0; i < N_VEC; i++) begin
            dev_write(MUX_A, {16'd0, tv_a[i]});
            dev_write(MUX_B, {16'd0, tv_b[i]});
            dev_write(MUX_SEL, {31'd0, tv_sel[i]});
            dev_write(MUX_CTRL, 32'd1);
            dev_read(MUX_RESULT, d);

            dev_read(MUX_A, d);
            check32("A readback", d, {16'd0, tv_a[i]});
            dev_read(MUX_B, d);
            check32("B readback", d, {16'd0, tv_b[i]});
            dev_read(MUX_SEL, d);
            check32("SEL readback", d, {31'd0, tv_sel[i]});
            dev_read(MUX_RESULT, d);

            exp = tv_sel[i] ? tv_b[i] : tv_a[i];
            check32("RESULT", d, {16'd0, exp});
            $display("  [%0d] a=%0d b=%0d sel=%0d -> result=%0d", i, tv_a[i], tv_b[i], tv_sel[i], d);
        end
    endtask

    task automatic test_calc();
        logic [31:0] d;
        logic [8:0]  exp;
        $display("== lab 2: calc (0x20) ==");
        dev_read(CALC_STATUS, d);
        check32("STATUS after reset", d, 32'h0);
        for (int i = 0; i < N_VEC; i++) begin
            dev_write(CALC_A, {16'd0, tv_a[i]});
            dev_write(CALC_B, {16'd0, tv_b[i]});
            dev_write(CALC_CTRL, 32'd1);
            dev_wait_done(CALC_STATUS);
            dev_read(CALC_RESULT, d);

            exp = ref_calc(tv_a[i], tv_b[i]);
            check32("RESULT", d, 32'(exp));
            $display("  [%0d] a=%0d b=%0d -> res =%0d", i, tv_a[i], tv_b[i], d);
        end
    endtask

    task automatic test_calc_pipe();
        logic [31:0] d;
        logic [8:0]  exp;
        $display("== lab 3: calc_pipe (0x40) ==");
        dev_read(PIPE_STATUS, d);
        check32("STATUS after reset", d, 32'h0);
        for (int i = 0; i < N_VEC; i++) begin
            dev_write(PIPE_A, {16'd0, tv_a[i]});
            dev_write(PIPE_B, {16'd0, tv_b[i]});
            dev_write(PIPE_CTRL, 32'd1);
            dev_wait_done(PIPE_STATUS);
            dev_read(PIPE_RESULT, d);

            exp = ref_calc(tv_a[i], tv_b[i]);
            check32("RESULT", d, 32'(exp));
            $display("  [%0d] a=%0d b=%0d -> res=%0d", i, tv_a[i], tv_b[i], d);
        end
    endtask

    task automatic test_decode();
        logic [31:0] d, prev;
        $display("== address decode ==");
        dev_read(8'h18, d);
        check32("unaligned read", d, 32'h0);
        dev_read(8'h60, d);
        check32("reserved device read", d, 32'h0);

        dev_write(MUX_A, 32'h0000_0BAD);
        dev_write(8'h19, 32'hFFFF_FFFF);
        dev_read(MUX_A, d);
        check32("unaligned write is ignored", d, 32'h0000_0BAD);

        dev_read(PIPE_A, prev);
        dev_write(8'h64, 32'hFFFF_FFFF);
        dev_read(PIPE_A, d);
        check32("reserved write is ignored", d, prev);
        $display("  decode ok");
    endtask

    initial begin
        init_vectors();

        rst_n = 1'b0;
        @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        test_mux();
        test_calc();
        test_calc_pipe();
        test_decode();

        $display("");
        if (errors != 0) begin
            $display("bus_tb FAILED: %0d error(s)", errors);
            $fatal(1);
        end
        $display("bus_tb PASSED! (mux %0d vec, calc %0d vec, calc_pipe %0d vec)", N_VEC, N_VEC, N_VEC);
        $finish;
    end

endmodule