`timescale 1ns / 1ps
`default_nettype none
`include "and4_driver.sv"

// Exhaustive testbench: applies all 2^4 = 16 input combinations.
module tb_and4;
logic clk;
logic rst;
logic dut_y;
logic dut_a;
logic dut_b;
logic dut_c;
logic dut_d;
logic exp_y;

and4_driver and4_drv;

localparam integer NUM_INPUTS = 4;
localparam integer NUM_COMBOS = 1 << NUM_INPUTS;
localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

integer err_count = 0;

// File dump settings
`ifdef WAVE_DUMP
initial begin
    $dumpfile("tb_and4.vcd");
    $dumpvars(0, tb_and4);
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
    and4_drv = new();
    for (int i = 0; i < NUM_COMBOS; i++) begin
        and4_drv.set_values(i);
        dut_a = and4_drv.a;
        dut_b = and4_drv.b;
        dut_c = and4_drv.c;
        dut_d = and4_drv.d;
        exp_y = dut_a & dut_b & dut_c & dut_d;
        #1;
        chk_and4:
        assert (dut_y === exp_y)
        else begin
            err_count++;
            $error("A=%0b B=%0b C=%0b D=%0b: expected %0b, got %0b", dut_a, dut_b, dut_c, dut_d, exp_y, dut_y);
        end
    end
    $display("tb_and4: %0d/%0d combinations passed", NUM_COMBOS - err_count, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
and4 dut (
    .Y(dut_y),
    .A(dut_a),
    .B(dut_b),
    .C(dut_c),
    .D(dut_d)
);

endmodule
`default_nettype wire
