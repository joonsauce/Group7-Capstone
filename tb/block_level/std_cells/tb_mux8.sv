`timescale 1ns / 1ps
`default_nettype none
`include "mux8_driver.sv"

module tb_mux8 #(
    parameter integer ITERATION_COUNT = 32768
);
logic clk;
logic rst;
logic dut_y;
logic dut_a0;
logic dut_a1;
logic dut_a2;
logic dut_a3;
logic dut_a4;
logic dut_a5;
logic dut_a6;
logic dut_a7;
logic dut_s0;
logic dut_s1;
logic dut_s2;
logic exp_y;

mux8_driver mux8_drv;

localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

// Coverage: which input combinations the random stimulus actually hit (report only)
localparam integer NUM_COMBOS = 2048;  // 2^11 for 11 inputs
bit seen [NUM_COMBOS];
integer num_seen = 0;

// File dump settings
`ifdef WAVE_DUMP
initial begin
    $dumpfile("tb_mux8.vcd");
    $dumpvars(0, tb_mux8);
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
        mux8_drv = new();
        repeat (ITERATION_COUNT) begin
            mux8_drv.drive_values();
            dut_a0 = mux8_drv.a0;
            dut_a1 = mux8_drv.a1;
            dut_a2 = mux8_drv.a2;
            dut_a3 = mux8_drv.a3;
            dut_a4 = mux8_drv.a4;
            dut_a5 = mux8_drv.a5;
            dut_a6 = mux8_drv.a6;
            dut_a7 = mux8_drv.a7;
            dut_s0 = mux8_drv.s0;
            dut_s1 = mux8_drv.s1;
            dut_s2 = mux8_drv.s2;
            exp_y = (dut_s2 ? (dut_s1 ? (dut_s0 ? dut_a7 : dut_a6) : (dut_s0 ? dut_a5 : dut_a4)) : (dut_s1 ? (dut_s0 ? dut_a3 : dut_a2) : (dut_s0 ? dut_a1 : dut_a0)));
            #1;
            chk_mux8:
            assert (dut_y === exp_y)
            else $error("A0=%0b A1=%0b A2=%0b A3=%0b A4=%0b A5=%0b A6=%0b A7=%0b S0=%0b S1=%0b S2=%0b: expected %0b, got %0b", dut_a0, dut_a1, dut_a2, dut_a3, dut_a4, dut_a5, dut_a6, dut_a7, dut_s0, dut_s1, dut_s2, exp_y, dut_y);
            if (!seen[{dut_s2, dut_s1, dut_s0, dut_a7, dut_a6, dut_a5, dut_a4, dut_a3, dut_a2, dut_a1, dut_a0}]) begin
                seen[{dut_s2, dut_s1, dut_s0, dut_a7, dut_a6, dut_a5, dut_a4, dut_a3, dut_a2, dut_a1, dut_a0}] = 1'b1;
                num_seen++;
            end
        end
    end
    $display("tb_mux8: %0d random iterations, %0d/%0d input combinations covered",
             ITERATION_COUNT, num_seen, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
mux8 dut (
    .Y(dut_y),
    .A0(dut_a0),
    .A1(dut_a1),
    .A2(dut_a2),
    .A3(dut_a3),
    .A4(dut_a4),
    .A5(dut_a5),
    .A6(dut_a6),
    .A7(dut_a7),
    .S0(dut_s0),
    .S1(dut_s1),
    .S2(dut_s2)
);

endmodule
`default_nettype wire
