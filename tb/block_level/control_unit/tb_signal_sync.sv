`timescale 1ns / 1ps
`default_nettype none

module tb_signal_sync #(
    parameter integer ITERATION_COUNT = 100,
    parameter integer N_SYNC = 2
);
    // need to `include AFTER parameter declarations
    `include "signal_sync_driver.sv"

    localparam time TIMEOUT = 300000;
    localparam CLK_PERIOD = 10;
    localparam MAX_ERRORS = 10;

    int error_count = 0;

    logic clk = 1'b0;
    logic rst = 1'b0;
    logic sync_in = 1'b0;
    wire  sync_out;

    realtime last_edge = 0;
    int edges;
    signal_sync_driver sync_drv;

// File dump settings
`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_signal_sync.vcd");
        $dumpvars(0, tb_signal_sync);
    end
`endif // WAVE_DUMP

    // End after timeout to prevent hangs
    initial begin
        #TIMEOUT;
        $fatal(1, "Signal synchronizer test timed out");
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

    // Clock logic
    always #(CLK_PERIOD / 2) begin
        clk = ~clk;
    end

    // sync_out may only change on a clk rising edge (no glitches)
    always @(posedge clk) last_edge = $realtime;
    always @(sync_out) begin
        if (!rst) begin
            assert ($realtime == last_edge)
            else begin
                error_count = error_count + 1;
                $error("sync_out changed between clock edges at %0t", $realtime);
            end
        end
    end

    // Scenario
    initial begin
        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end
        if (N_SYNC < 2) begin
            $fatal(1, "N_SYNC must be >= 2 (SYN-02)");
        end

        sync_drv = new();

        // SYN-07: while rst is HI, sync_out is 0 even with sync_in HI
        rst = 1'b1;
        sync_in = 1'b1;
        repeat (N_SYNC + 2) @(posedge clk);
        #0.1;
        assert (sync_out == 1'b0)
        else begin
            error_count = error_count + 1;
            $error("reset: expected sync_out 0, got %0b", sync_out);
        end
        sync_in = 1'b0;
        @(negedge clk);
        rst = 1'b0;
        repeat (N_SYNC + 1) @(posedge clk);

        // SYN-01, SYN-06: each change of sync_in reaches sync_out after N_SYNC edges
        repeat (ITERATION_COUNT) begin
            sync_drv.drive_values(sync_in);

            @(posedge clk);
            #(CLK_PERIOD * sync_drv.phase_pct / 100.0);
            sync_in = sync_drv.sync_in;

            edges = 0;
            while (sync_out !== sync_in && edges <= N_SYNC + 1) begin
                @(posedge clk);
                #0.1;
                edges++;
            end

            assert (sync_out === sync_in && edges <= N_SYNC + 1)
            else begin
                error_count = error_count + 1;
                $error("sync_in=%0b: sync_out did not follow within N_SYNC+1 edges", sync_in);
            end
            assert (edges == N_SYNC)
            else begin
                error_count = error_count + 1;
                $error("sync_in=%0b: expected latency %0d edges, got %0d", sync_in, N_SYNC, edges);
            end

            // SYN-05: hold the value at least 2 clk_dst cycles before the next change
            repeat (sync_drv.hold_cycles) @(posedge clk);
        end
        $finish(2);
    end

    // DUT instantiation
    signal_sync #(
        .N_SYNC(N_SYNC)
    ) dut (
        .clk_dst(clk),
        .rst(rst),
        .sync_in(sync_in),
        .sync_out(sync_out)
    );
endmodule
`default_nettype wire
