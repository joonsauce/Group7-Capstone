`timescale 1ns / 1ps
`default_nettype none
`include "mux2_driver.sv"

// Exhaustive testbench: applies all 2^3 = 8 input combinations.
module tb_mux2;
logic clk;
logic rst;
logic dut_y;
logic dut_a0;
logic dut_a1;
logic dut_s;
logic exp_y;

mux2_driver mux2_drv;

localparam integer NUM_INPUTS = 3;
localparam integer NUM_COMBOS = 1 << NUM_INPUTS;
localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

integer err_count = 0;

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
    mux2_drv = new();
    for (int i = 0; i < NUM_COMBOS; i++) begin
        mux2_drv.set_values(i);
        dut_a0 = mux2_drv.a0;
        dut_a1 = mux2_drv.a1;
        dut_s = mux2_drv.s;
        exp_y = dut_s ? dut_a1 : dut_a0;
        #1;
        chk_mux2:
        assert (dut_y === exp_y)
        else begin
            err_count++;
            $error("A0=%0b A1=%0b S=%0b: expected %0b, got %0b", dut_a0, dut_a1, dut_s, exp_y, dut_y);
        end
    end
    $display("tb_mux2: %0d/%0d combinations passed", NUM_COMBOS - err_count, NUM_COMBOS);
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
