`timescale 1ns / 1ps
`default_nettype none
`include "nand3_driver.sv"

module tb_nand3 #(
    parameter integer ITERATION_COUNT = 128
);
logic clk;
logic rst;
logic dut_y;
logic dut_a;
logic dut_b;
logic dut_c;
logic exp_y;

nand3_driver nand3_drv;

localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

// Coverage: which input combinations the random stimulus actually hit (report only)
localparam integer NUM_COMBOS = 8;  // 2^3 for 3 inputs
bit seen [NUM_COMBOS];
integer num_seen = 0;

// File dump settings
`ifdef WAVE_DUMP
initial begin
    $dumpfile("tb_nand3.vcd");
    $dumpvars(0, tb_nand3);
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
        nand3_drv = new();
        repeat (ITERATION_COUNT) begin
            nand3_drv.drive_values();
            dut_a = nand3_drv.a;
            dut_b = nand3_drv.b;
            dut_c = nand3_drv.c;
            exp_y = ~(dut_a & dut_b & dut_c);
            #1;
            chk_nand3:
            assert (dut_y === exp_y)
            else $error("A=%0b B=%0b C=%0b: expected %0b, got %0b", dut_a, dut_b, dut_c, exp_y, dut_y);
            if (!seen[{dut_c, dut_b, dut_a}]) begin
                seen[{dut_c, dut_b, dut_a}] = 1'b1;
                num_seen++;
            end
        end
    end
    $display("tb_nand3: %0d random iterations, %0d/%0d input combinations covered",
             ITERATION_COUNT, num_seen, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
nand3 dut (
    .Y(dut_y),
    .A(dut_a),
    .B(dut_b),
    .C(dut_c)
);

endmodule
`default_nettype wire
