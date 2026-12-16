`timescale 1ns/1ps

module wrappers_tb;

    localparam logic [7:0] MUX_CTRL   = 8'h00;
    localparam logic [7:0] MUX_A      = 8'h04;
    localparam logic [7:0] MUX_B      = 8'h08;
    localparam logic [7:0] MUX_SEL    = 8'h0C;
    localparam logic [7:0] MUX_RESULT = 8'h10;

    localparam logic [7:0] CALC_CTRL   = 8'h20;
    localparam logic [7:0] CALC_STATUS = 8'h24;
    localparam logic [7:0] CALC_A      = 8'h28;
    localparam logic [7:0] CALC_B      = 8'h2C;
    localparam logic [7:0] CALC_RESULT = 8'h30;

    localparam logic [7:0] PIPE_CTRL   = 8'h40;
    localparam logic [7:0] PIPE_STATUS = 8'h44;
    localparam logic [7:0] PIPE_A      = 8'h48;
    localparam logic [7:0] PIPE_B      = 8'h4C;
    localparam logic [7:0] PIPE_RESULT = 8'h50;

    logic clk = 1'b0;
    logic rst_n = 1'b1;

    logic [7:0]  addr_v  = '0;
    logic [31:0] wdata_v = '0;
    logic        write_v = 1'b0;
    logic        valid_v = 1'b0;
    wire  [31:0] rdata;

    bus_interconnect dut (
        .clk_i  (clk),
        .rst_n_i(rst_n),
        .addr_i (addr_v),
        .wdata_i(wdata_v),
        .write_i(write_v),
        .valid_i(valid_v),
        .rdata_o(rdata)
    );

    // Iverilog output for gtkwave
    initial begin
        $dumpfile("wrappers_tb.vcd");
        $dumpvars(0, wrappers_tb);
    end

    // Clock with freq (100 MHz)
    initial begin
        forever begin
            #5 clk = ~clk;
        end
    end

    task automatic bus_write(input logic [7:0] a, input logic [31:0] d);
        @(negedge clk);
        addr_v  = a;
        wdata_v = d;
        write_v = 1'b1;
        valid_v = 1'b1;
        @(negedge clk);
        write_v = 1'b0;
        valid_v = 1'b0;
    endtask

    task automatic bus_read(input logic [7:0] a, output logic [31:0] d);
        @(negedge clk);
        addr_v  = a;
        write_v = 1'b0;
        valid_v = 1'b1;
        @(negedge clk);
        valid_v = 1'b0;
        d = rdata;
    endtask

    task automatic check32(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            $display("ERROR: %s expected=0x%08h got=0x%08h", name, exp, got);
            $fatal(1);
        end
        $display("  %-16s = 0x%08h", name, got);
    endtask

    task automatic bus_poll(input logic [7:0] status_addr);
        logic [31:0] st;
        int          guard;
        guard = 0;
        do begin
            bus_read(status_addr, st);
            guard++;
            if (guard > 5000) begin
                $display("ERROR: timeout polling 0x%02h, status=0x%08h", status_addr, st);
                $fatal(1);
            end
        end while (st[0] !== 1'b1);
    endtask

    function automatic logic [8:0] calc_ref(input logic [15:0] va, input logic [15:0] vb);
        int ca, sb;
        ca = int'($floor(real'(va) ** (1.0 / 3.0) + 1.0e-9));
        sb = int'($floor($sqrt(real'(vb))));
        return 9'(ca + sb);
    endfunction

    logic [31:0] d;

    initial begin
        rst_n = 1'b0;
        @(negedge clk);
        rst_n = 1'b1;

        $display("== mux (0x00) ==");
        bus_write(MUX_A, 32'hDEAD_1234);
        bus_write(MUX_B, 32'hBEEF_ABCD);
        bus_write(MUX_SEL, 32'h1);
        bus_write(MUX_CTRL, 32'h1);
        bus_read(MUX_RESULT, d);
        check32("mux sel=1", d, 32'h0000_ABCD);

        bus_write(MUX_SEL, 32'h0);
        bus_read(MUX_SEL, d);
        check32("mux sel", d, 32'h0);
        bus_write(MUX_CTRL, 32'h1);
        bus_read(MUX_RESULT, d);
        check32("mux sel=0", d, 32'h0000_1234);
        bus_read(MUX_A, d);
        check32("mux a", d, 32'h0000_1234);

        $display("== calc (0x20) ==");
        bus_read(CALC_STATUS, d);
        check32("calc status", d, 32'h0);
        bus_write(CALC_A, 32'd27);
        bus_write(CALC_B, 32'd100);
        bus_write(CALC_CTRL, 32'h1);
        bus_poll(CALC_STATUS);
        bus_read(CALC_RESULT, d);
        check32("calc 27/100", d, 32'(calc_ref(16'd27, 16'd100)));

        bus_write(CALC_A, 32'd0);
        bus_write(CALC_B, 32'd0);
        bus_write(CALC_CTRL, 32'h1);
        bus_poll(CALC_STATUS);
        bus_read(CALC_RESULT, d);
        check32("calc 0/0", d, 32'h0);

        $display("== calc_pipe (0x40) ==");
        bus_read(PIPE_STATUS, d);
        check32("pipe status", d, 32'h0);
        bus_write(PIPE_A, 32'd27);
        bus_write(PIPE_B, 32'd100);
        bus_write(PIPE_CTRL, 32'h1);
        bus_read(PIPE_STATUS, d);
        check32("pipe busy", d, 32'h2);
        bus_poll(PIPE_STATUS);
        bus_read(PIPE_RESULT, d);
        check32("pipe 27/100", d, 32'(calc_ref(16'd27, 16'd100)));
        bus_read(PIPE_STATUS, d);
        check32("pipe sticky", d, 32'h1);

        $display("== decode ==");
        bus_read(8'h18, d);
        check32("mux unaligned", d, 32'h0);
        bus_read(8'h60, d);
        check32("reserved dev", d, 32'h0);

        $display("wrappers_tb PASSED!");
        $finish;
    end

endmodule