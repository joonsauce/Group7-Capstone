`timescale 1ns / 1ps
`default_nettype none

module tb_reset_sync #(
    parameter integer ITERATION_COUNT = 100,
    parameter integer N_SYNC = 2
);
    // need to `include AFTER parameter declarations
    `include "reset_sync_driver.sv"

    localparam time TIMEOUT = 300000;
    localparam CLK_PERIOD = 10;
    localparam MAX_ERRORS = 10;

    int error_count = 0;

    logic clk = 1'b0;
    logic clk_en = 1'b1;          // lets the test stop the clock
    logic rst = 1'b0;
    wire  rst_dst;

    realtime last_edge = 0;
    int edges;
    reset_sync_driver rst_drv;

// File dump settings
`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_reset_sync.vcd");
        $dumpvars(0, tb_reset_sync);
    end
`endif // WAVE_DUMP

    // End after timeout to prevent hangs
    initial begin
        #TIMEOUT;
        $fatal(1, "Reset synchronizer test timed out");
    end

    // End if error count reached
    initial begin
        forever begin
            #1;
            if (error_count >= MAX_ERRORS) begin
                $fatal(1, "Max error count reached!");
            end
        end
    end

    // Clock logic (can be stopped)
    always #(CLK_PERIOD / 2) begin
        if (clk_en) clk = ~clk;
    end

    // RST-03: rst_dst may only fall on a clk rising edge
    always @(posedge clk) last_edge = $realtime;
    always @(negedge rst_dst) begin
        assert ($realtime == last_edge)
        else begin
            error_count = error_count + 1;
            $error("rst_dst released between clock edges at %0t", $realtime);
        end
    end

    // Scenario
    initial begin
        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end
        if (N_SYNC < 2) begin
            $fatal(1, "N_SYNC must be >= 2");
        end

        rst_drv = new();

        // Start in reset, then release so every iteration starts from rst_dst = 0
        rst = 1'b1;
        repeat (2) @(posedge clk);
        rst = 1'b0;
        repeat (N_SYNC + 1) @(posedge clk);

        repeat (ITERATION_COUNT) begin
            rst_drv.drive_values();

            // RST-02: rst_dst goes HI as soon as rst does, with or without a clock
            @(posedge clk);
            #(CLK_PERIOD * rst_drv.assert_pct / 100.0);
            if (rst_drv.stop_clock) clk_en = 1'b0;
            rst = 1'b1;
            #0.1;
            assert (rst_dst == 1'b1)
            else begin
                error_count = error_count + 1;
                $error("rst_dst did not go HI immediately (clock %s)", rst_drv.stop_clock ? "stopped" : "running");
            end

            // Hold reset, then restart the clock if it was stopped
            if (rst_drv.stop_clock) begin
                #(CLK_PERIOD * rst_drv.assert_cycles);
                assert (rst_dst == 1'b1)
                else begin
                    error_count = error_count + 1;
                    $error("rst_dst dropped while rst was HI and the clock was stopped");
                end
                clk_en = 1'b1;
            end
            repeat (rst_drv.assert_cycles) @(posedge clk);

            // RST-03: rst_dst goes LO after exactly N_SYNC rising edges
            #(CLK_PERIOD * rst_drv.release_pct / 100.0);
            rst = 1'b0;
            edges = 0;
            while (rst_dst !== 1'b0 && edges <= N_SYNC + 1) begin
                @(posedge clk);
                #0.1;
                edges++;
            end
            assert (rst_dst === 1'b0 && edges == N_SYNC)
            else begin
                error_count = error_count + 1;
                $error("rst_dst release: expected %0d edges, got %0d (rst_dst=%0b)", N_SYNC, edges, rst_dst);
            end

            repeat ($urandom_range(1, 4)) @(posedge clk);
        end
        $finish(2);
    end

    // DUT instantiation
    reset_sync #(
        .N_SYNC(N_SYNC)
    ) dut (
        .clk_dst(clk),
        .rst(rst),
        .rst_dst(rst_dst)
    );
endmodule
`default_nettype wire
