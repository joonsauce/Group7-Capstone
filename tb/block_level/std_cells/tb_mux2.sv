`timescale 1ns / 1ps
`default_nettype none
`include "mux2_driver.sv"

module tb_mux2 #(
    parameter integer ITERATION_COUNT = 128
);
logic clk;
logic rst;
logic dut_y;
logic dut_a0;
logic dut_a1;
logic dut_s;
logic exp_y;

mux2_driver mux2_drv;

localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

// Coverage: which input combinations the random stimulus actually hit (report only)
localparam integer NUM_COMBOS = 8;  // 2^3 for 3 inputs
bit seen [NUM_COMBOS];
integer num_seen = 0;

// File dump settings
`ifdef WAVE_DUMP
initial begin
    $dumpfile("tb_mux2.vcd");
    $dumpvars(0, tb_mux2);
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
        mux2_drv = new();
        repeat (ITERATION_COUNT) begin
            mux2_drv.drive_values();
            dut_a0 = mux2_drv.a0;
            dut_a1 = mux2_drv.a1;
            dut_s = mux2_drv.s;
            exp_y = dut_s ? dut_a1 : dut_a0;
            #1;
            chk_mux2:
            assert (dut_y === exp_y)
            else $error("A0=%0b A1=%0b S=%0b: expected %0b, got %0b", dut_a0, dut_a1, dut_s, exp_y, dut_y);
            if (!seen[{dut_s, dut_a1, dut_a0}]) begin
                seen[{dut_s, dut_a1, dut_a0}] = 1'b1;
                num_seen++;
            end
        end
    end
    $display("tb_mux2: %0d random iterations, %0d/%0d input combinations covered",
             ITERATION_COUNT, num_seen, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
mux2 dut (
    .Y(dut_y),
    .A0(dut_a0),
    .A1(dut_a1),
    .S(dut_s)
);

endmodule
`default_nettype wire
