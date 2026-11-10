`timescale 1ns / 1ps
`default_nettype none
`include "buf1_driver.sv"

// Exhaustive testbench: applies all 2^1 = 2 input combinations.
module tb_buf1;
logic clk;
logic rst;
logic dut_y;
logic dut_a;
logic exp_y;

buf1_driver buf1_drv;

localparam integer NUM_INPUTS = 1;
localparam integer NUM_COMBOS = 1 << NUM_INPUTS;
localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

integer err_count = 0;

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
    buf1_drv = new();
    for (int i = 0; i < NUM_COMBOS; i++) begin
        buf1_drv.set_values(i);
        dut_a = buf1_drv.a;
        exp_y = dut_a;
        #1;
        chk_buf1:
        assert (dut_y === exp_y)
        else begin
            err_count++;
            $error("A=%0b: expected %0b, got %0b", dut_a, exp_y, dut_y);
        end
    end
    $display("tb_buf1: %0d/%0d combinations passed", NUM_COMBOS - err_count, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
buf1 dut (
    .Y(dut_y),
    .A(dut_a)
);

endmodule
`default_nettype wire
