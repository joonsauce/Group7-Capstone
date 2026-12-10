`timescale 1ns / 1ps
`default_nettype none
`include "pe_driver.sv"

module tb_pe #(
    parameter integer DATA_W          = 16,
    parameter integer ACC_W           = 64,
    parameter integer ITERATION_COUNT = 200
);

    localparam time TIMEOUT    = 300000;
    localparam integer CLK_PERIOD = 10;

    logic clk;
    logic rst;

    // DUT inputs
    logic signed [DATA_W-1:0] dut_idat_activation;
    logic signed [DATA_W-1:0] dut_idat_weight;
    logic signed [ACC_W-1:0]  dut_idat_addend;
    logic                     dut_ictl_weight_buf_en;
    logic                     dut_ictl_weight_shift_en;

    // DUT outputs
    logic signed [DATA_W-1:0] dut_odat_activation;
    logic signed [DATA_W-1:0] dut_odat_weight;
    logic signed [ACC_W-1:0]  dut_odat_result;

    // Golden reference state
    logic signed [DATA_W-1:0]     exp_act_reg;
    logic signed [ACC_W-1:0]      exp_addend_reg;
    logic signed [DATA_W-1:0]     exp_weight_buf;
    logic signed [DATA_W-1:0]     exp_weight_reg;
    logic signed [(2*DATA_W)-1:0] exp_product;
    logic signed [ACC_W-1:0]      exp_result;

    integer err_count;
    pe_driver pe_drv;

    // File dump settings
`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_pe.vcd");
        $dumpvars(0, tb_pe);
    end
`endif // WAVE_DUMP

    // End after timeout to prevent hangs
    initial begin
        #TIMEOUT;
        $fatal(2, "Test timed out");
    end

    // Clock generation
    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // Golden reference model (matches pe.v posedge-triggered FFs and combinational MAC)
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            exp_act_reg    <= '0;
            exp_addend_reg <= '0;
            exp_weight_buf <= '0;
            exp_weight_reg <= '0;
        end else begin
            exp_act_reg    <= dut_idat_activation;
            exp_addend_reg <= dut_idat_addend;
            if (dut_ictl_weight_buf_en)
                exp_weight_buf <= dut_idat_weight;
            if (dut_ictl_weight_shift_en)
                exp_weight_reg <= exp_weight_buf;
        end
    end

    assign exp_product = exp_act_reg * exp_weight_reg;
    assign exp_result  = exp_addend_reg +
        {{(ACC_W-2*DATA_W){exp_product[2*DATA_W-1]}}, exp_product};

    task automatic check_outputs(input string tag);
        #1;
        assert (dut_odat_activation === exp_act_reg)
        else begin
            $error("[%s] odat_activation mismatch: expected %0d, got %0d",
                   tag, exp_act_reg, dut_odat_activation);
            err_count = err_count + 1;
        end

        assert (dut_odat_weight === exp_weight_buf)
        else begin
            $error("[%s] odat_weight mismatch: expected %0d, got %0d",
                   tag, exp_weight_buf, dut_odat_weight);
            err_count = err_count + 1;
        end

        assert (dut_odat_result === exp_result)
        else begin
            $error("[%s] odat_result mismatch: expected %0d, got %0d (act=%0d, w=%0d, addend_reg=%0d)",
                   tag, exp_result, dut_odat_result, exp_act_reg, exp_weight_reg, exp_addend_reg);
            err_count = err_count + 1;
        end
    endtask

    task automatic drive_cycle(
        input logic signed [DATA_W-1:0] act,
        input logic signed [DATA_W-1:0] wt,
        input logic signed [ACC_W-1:0]  addend,
        input logic                     w_buf_en,
        input logic                     w_shift_en,
        input string                    tag
    );
        @(negedge clk);
        dut_idat_activation      = act;
        dut_idat_weight          = wt;
        dut_idat_addend          = addend;
        dut_ictl_weight_buf_en   = w_buf_en;
        dut_ictl_weight_shift_en = w_shift_en;
        @(posedge clk);
        check_outputs(tag);
    endtask

    // Test scenario
    initial begin
        err_count                = 0;
        rst                      = 1'b1;
        dut_idat_activation      = '0;
        dut_idat_weight          = '0;
        dut_idat_addend          = '0;
        dut_ictl_weight_buf_en   = 1'b0;
        dut_ictl_weight_shift_en = 1'b0;

        if (ITERATION_COUNT <= 0) begin
            $fatal(2, "ITERATION_COUNT must be > 0");
        end

        // 1. Verify reset behavior
        repeat (3) @(posedge clk);
        check_outputs("reset_active");
        @(negedge clk);
        rst = 1'b0;
        check_outputs("reset_release");

        // 2. Directed test: weight buffer load, hold, and shift into weight_reg
        // Load weight = 5 into weight_buf (weight_reg stays 0)
        drive_cycle(16'sd3, 16'sd5, 64'sd100, 1'b1, 1'b0, "load_wbuf_5");
        // Disable buf_en and change idat_weight -> weight_buf must hold 5; shift 5 into weight_reg
        drive_cycle(16'sd4, 16'sd99, 64'sd10, 1'b0, 1'b1, "hold_wbuf_shift_5");
        // Now act=4, weight_reg=5, addend_reg=10 -> result=30 above; test negative act next
        drive_cycle(-16'sd7, 16'sd12, 64'sd0, 1'b0, 1'b0, "mac_neg_act");
        // Verify simultaneous buf_en & shift_en: weight_reg latches old weight_buf (5), weight_buf gets -3
        drive_cycle(16'sd2, -16'sd3, -64'sd10, 1'b1, 1'b1, "simul_buf_shift");
        // Shift -3 into weight_reg and test negative * negative
        drive_cycle(-16'sd6, 16'sd0, 64'sd1, 1'b0, 1'b1, "shift_neg_w");
        // Exercise signed extremes (-32768 * -32768 and -32768 * 32767)
        drive_cycle(-16'sd32768, -16'sd32768, 64'sd0, 1'b1, 1'b0, "load_min_w");
        drive_cycle(-16'sd32768, 16'sd32767, -64'sd1, 1'b1, 1'b1, "min_x_min");
        drive_cycle(16'sd32767, 16'sd0, 64'sd500, 1'b0, 1'b1, "max_x_max_or_min");

        // 3. Randomized stress test
        pe_drv = new();
        for (int i = 0; i < ITERATION_COUNT; i++) begin
            pe_drv.drive_values();
            drive_cycle(
                pe_drv.activation,
                pe_drv.weight,
                pe_drv.addend,
                pe_drv.weight_buf_en,
                pe_drv.weight_shift_en,
                $sformatf("rand_%0d", i)
            );
        end

        // 4. Mid-run reset check
        @(negedge clk);
        rst = 1'b1;
        dut_idat_addend = 64'sd42;
        #1;
        check_outputs("mid_run_reset");

        if (err_count == 0) begin
            $display("tb_pe PASSED (%0d randomized iterations)", ITERATION_COUNT);
        end else begin
            $fatal(1, "tb_pe FAILED with %0d error(s)", err_count);
        end

        $finish(0);
    end

    // DUT instantiation
    pe #(
        .DATA_W(DATA_W),
        .ACC_W(ACC_W)
    ) dut (
        .ick_sa_clk           (clk),
        .ictl_sa_rst          (rst),
        .idat_activation      (dut_idat_activation),
        .idat_weight          (dut_idat_weight),
        .idat_addend          (dut_idat_addend),
        .ictl_weight_buf_en   (dut_ictl_weight_buf_en),
        .ictl_weight_shift_en (dut_ictl_weight_shift_en),
        .odat_activation      (dut_odat_activation),
        .odat_weight          (dut_odat_weight),
        .odat_result          (dut_odat_result)
    );

endmodule
`default_nettype wire
