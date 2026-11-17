`timescale 1ns / 1ps
`default_nettype none
`include "nor2_driver.sv"

module tb_nor2 #(
    parameter integer ITERATION_COUNT = 100
);
logic clk;
logic rst;
logic dut_y;
logic dut_a;
logic dut_b;
logic exp_y;

nor2_driver nor2_drv;

localparam time TIMEOUT = 300000;
localparam CLK_PERIOD = 5;

// Coverage: which input combinations the random stimulus actually hit (report only)
localparam integer NUM_COMBOS = 4;  // 2^2 for 2 inputs
bit seen [NUM_COMBOS];
integer num_seen = 0;

// File dump settings
`ifdef WAVE_DUMP
initial begin
    $dumpfile("tb_nor2.vcd");
    $dumpvars(0, tb_nor2);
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
        nor2_drv = new();
        repeat (ITERATION_COUNT) begin
            nor2_drv.drive_values();
            dut_a = nor2_drv.a;
            dut_b = nor2_drv.b;
            exp_y = ~(dut_a | dut_b);
            #1;
            chk_nor2:
            assert (dut_y === exp_y)
            else $error("A=%0b B=%0b: expected %0b, got %0b", dut_a, dut_b, exp_y, dut_y);
            if (!seen[{dut_b, dut_a}]) begin
                seen[{dut_b, dut_a}] = 1'b1;
                num_seen++;
            end
        end
    end
    $display("tb_nor2: %0d random iterations, %0d/%0d input combinations covered",
             ITERATION_COUNT, num_seen, NUM_COMBOS);
    $finish(2);
end

// DUT instantiation
nor2 dut (
    .Y(dut_y),
    .A(dut_a),
    .B(dut_b)
);

endmodule
`default_nettype wire
