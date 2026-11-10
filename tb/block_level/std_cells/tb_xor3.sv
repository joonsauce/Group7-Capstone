`timescale 1ns / 1ps
`default_nettype none
`include "xor3_driver.sv"

// Exhaustive testbench: applies all 2^3 = 8 input combinations.
module tb_xor3;
logic clk;
logic rst;
logic dut_y;
logic dut_a;
logic dut_b;
logic dut_c;
logic exp_y;

xor3_driver xor3_drv;

localparam integer NUM_INPUTS = 3;
localparam integer NUM_COMBOS = 1 << NUM_INPUTS;
localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

integer err_count = 0;

// File dump settings
`ifdef WAVE_DUMP
initial begin
    $dumpfile("tb_xor3.vcd");
    $dumpvars(0, tb_xor3);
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
    xor3_drv = new();
    for (int i = 0; i < NUM_COMBOS; i++) begin
        xor3_drv.set_values(i);
        dut_a = xor3_drv.a;
        dut_b = xor3_drv.b;
        dut_c = xor3_drv.c;
        exp_y = dut_a ^ dut_b ^ dut_c;
        #1;
        chk_xor3:
        assert (dut_y === exp_y)
        else begin
            err_count++;
            $error("A=%0b B=%0b C=%0b: expected %0b, got %0b", dut_a, dut_b, dut_c, exp_y, dut_y);
        end
    end
    $display("tb_xor3: %0d/%0d combinations passed", NUM_COMBOS - err_count, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
xor3 dut (
    .Y(dut_y),
    .A(dut_a),
    .B(dut_b),
    .C(dut_c)
);

endmodule
`default_nettype wire
