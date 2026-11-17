`timescale 1ns / 1ps
`default_nettype none
`include "buf1_driver.sv"

module tb_buf1 #(
    parameter integer ITERATION_COUNT = 100
);
logic clk;
logic rst;
logic dut_y;
logic dut_a;
logic exp_y;

buf1_driver buf1_drv;

localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

// Coverage: which input combinations the random stimulus actually hit (report only)
localparam integer NUM_COMBOS = 2;  // 2^1 for 1 input
bit seen [NUM_COMBOS];
integer num_seen = 0;

// File dump settings
`ifdef WAVE_DUMP
initial begin
    $dumpfile("tb_buf1.vcd");
    $dumpvars(0, tb_buf1);
end
`endif // WAVE_DUMP

// End after timeout to prevent hangs
initial begin
    #TIMEOUT;
    $fatal(2, "Test timed out");
end

// Clock logic
always #(CLK_PERIOD/2) clk = ~clk;

// Startup behavior
initial begin
    rst <= 1'b1;
    clk <= 1'b0;
    repeat (5) @(posedge clk);
    rst <= 1'b0;
end

// Scenario
initial begin
    if (ITERATION_COUNT < 0) begin
        $fatal(2, "ITERATION_COUNT must be > 0");
    end else begin
        buf1_drv = new();
        repeat (ITERATION_COUNT) begin
            buf1_drv.drive_values();
            dut_a = buf1_drv.a;
            exp_y = dut_a;
            #1;
            chk_buf1:
            assert (dut_y === exp_y)
            else $error("A=%0b: expected %0b, got %0b", dut_a, exp_y, dut_y);
            if (!seen[{dut_a}]) begin
                seen[{dut_a}] = 1'b1;
                num_seen++;
            end
        end
    end
    $display("tb_buf1: %0d random iterations, %0d/%0d input combinations covered",
             ITERATION_COUNT, num_seen, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
buf1 dut (
    .Y(dut_y),
    .A(dut_a)
);

endmodule
`default_nettype wire
