`timescale 1ns / 1ps
`default_nettype none
`include "systolic_array_driver.sv"

module tb_systolic_array #(
    parameter integer ROWS            = 4,
    parameter integer COLS            = 4,
    parameter integer DATA_W          = 16,
    parameter integer ACC_W           = 64,
    parameter integer ITERATION_COUNT = 50
);

    localparam time    TIMEOUT    = 500000;
    localparam integer CLK_PERIOD = 10;

    logic clk;
    logic rst;

    // DUT inputs
    logic                              dut_ictl_weight_buf_en;
    logic                              dut_ictl_weight_shift_en;
    logic signed [ROWS*DATA_W-1:0]     dut_idat_activation;
    logic signed [COLS*DATA_W-1:0]     dut_idat_weight;
    logic signed [COLS*DATA_W-1:0]     dut_idat_addend;

    // DUT outputs
    logic signed [COLS*ACC_W-1:0]      dut_odat_result;

    // Hierarchical RTL probes for weight buffer & active weight register checks
    wire signed [DATA_W-1:0] probe_weight_buf [0:ROWS-1][0:COLS-1];
    wire signed [DATA_W-1:0] probe_weight_reg [0:ROWS-1][0:COLS-1];

    genvar gr, gc;
    generate
        for (gr = 0; gr < ROWS; gr = gr + 1) begin : gen_probe_r
            for (gc = 0; gc < COLS; gc = gc + 1) begin : gen_probe_c
                assign probe_weight_buf[gr][gc] = dut.gen_row[gr].gen_col[gc].u_pe.weight_buf;
                assign probe_weight_reg[gr][gc] = dut.gen_row[gr].gen_col[gc].u_pe.weight_reg;
            end
        end
    endgenerate

    // Cycle-accurate golden reference state (matches input-registered activation/addend PEs)
    logic signed [DATA_W-1:0] exp_act_reg    [0:ROWS-1][0:COLS-1];
    logic signed [ACC_W-1:0]  exp_addend_reg [0:ROWS-1][0:COLS-1];
    logic signed [DATA_W-1:0] exp_weight_buf [0:ROWS-1][0:COLS-1];
    logic signed [DATA_W-1:0] exp_weight_reg [0:ROWS-1][0:COLS-1];
    wire  signed [ACC_W-1:0]  exp_psum       [0:ROWS-1][0:COLS-1];

    generate
        for (gr = 0; gr < ROWS; gr = gr + 1) begin : gen_exp_r
            for (gc = 0; gc < COLS; gc = gc + 1) begin : gen_exp_c
                wire signed [(2*DATA_W)-1:0] exp_prod = exp_act_reg[gr][gc] * exp_weight_reg[gr][gc];
                assign exp_psum[gr][gc] = exp_addend_reg[gr][gc] +
                    {{(ACC_W-2*DATA_W){exp_prod[2*DATA_W-1]}}, exp_prod};
            end
        end
    endgenerate

    // Matrices for directed and randomized tests
    logic signed [DATA_W-1:0] test_a [0:ROWS-1][0:COLS-1];
    logic signed [DATA_W-1:0] test_w [0:ROWS-1][0:COLS-1];
    logic signed [DATA_W-1:0] test_b [0:ROWS-1][0:COLS-1];
    logic signed [ACC_W-1:0]  ref_c  [0:ROWS-1][0:COLS-1];

    integer err_count;
    systolic_array_driver sa_drv;

    // File dump settings
`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_systolic_array.vcd");
        $dumpvars(0, tb_systolic_array);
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

    // Golden reference model mirroring all PE registers (activation_reg, addend_reg, weights)
    always @(posedge clk or posedge rst) begin : golden_seq
        integer r, c;
        logic signed [DATA_W-1:0] addend_col;
        if (rst) begin
            for (r = 0; r < ROWS; r = r + 1) begin
                for (c = 0; c < COLS; c = c + 1) begin
                    exp_act_reg[r][c]    <= '0;
                    exp_addend_reg[r][c] <= '0;
                    exp_weight_buf[r][c] <= '0;
                    exp_weight_reg[r][c] <= '0;
                end
            end
        end else begin
            for (r = 0; r < ROWS; r = r + 1) begin
                for (c = 0; c < COLS; c = c + 1) begin
                    if (c == 0)
                        exp_act_reg[r][c] <= dut_idat_activation[r*DATA_W +: DATA_W];
                    else
                        exp_act_reg[r][c] <= exp_act_reg[r][c-1];

                    if (dut_ictl_weight_buf_en) begin
                        if (r == 0)
                            exp_weight_buf[r][c] <= dut_idat_weight[c*DATA_W +: DATA_W];
                        else
                            exp_weight_buf[r][c] <= exp_weight_buf[r-1][c];
                    end

                    if (dut_ictl_weight_shift_en) begin
                        exp_weight_reg[r][c] <= exp_weight_buf[r][c];
                    end

                    if (r == 0) begin
                        addend_col = dut_idat_addend[c*DATA_W +: DATA_W];
                        exp_addend_reg[0][c] <= {{(ACC_W-DATA_W){addend_col[DATA_W-1]}}, addend_col};
                    end else begin
                        exp_addend_reg[r][c] <= exp_psum[r-1][c];
                    end
                end
            end
        end
    end

    task automatic check_outputs(input string tag);
        integer r, c;
        logic signed [ACC_W-1:0] got_col;
        #1;

        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                assert (probe_weight_buf[r][c] === exp_weight_buf[r][c])
                else begin
                    $error("[%s] weight_buf[%0d][%0d] mismatch: expected %0d, got %0d",
                           tag, r, c, exp_weight_buf[r][c], probe_weight_buf[r][c]);
                    err_count = err_count + 1;
                end

                assert (probe_weight_reg[r][c] === exp_weight_reg[r][c])
                else begin
                    $error("[%s] weight_reg[%0d][%0d] mismatch: expected %0d, got %0d",
                           tag, r, c, exp_weight_reg[r][c], probe_weight_reg[r][c]);
                    err_count = err_count + 1;
                end
            end
        end

        for (c = 0; c < COLS; c = c + 1) begin
            got_col = dut_odat_result[c*ACC_W +: ACC_W];
            assert (got_col === exp_psum[ROWS-1][c])
            else begin
                $error("[%s] odat_result[%0d] mismatch: expected %0d, got %0d",
                       tag, c, exp_psum[ROWS-1][c], got_col);
                err_count = err_count + 1;
            end
        end
    endtask

    task automatic drive_cycle_from_drv(input string tag);
        @(negedge clk);
        dut_idat_activation      = sa_drv.activation;
        dut_idat_weight          = sa_drv.weight;
        dut_idat_addend          = sa_drv.addend;
        dut_ictl_weight_buf_en   = sa_drv.weight_buf_en;
        dut_ictl_weight_shift_en = sa_drv.weight_shift_en;
        @(posedge clk);
        check_outputs(tag);
    endtask

    // Load test_w into weight_buf using sa_drv.set_weights() & sa_drv.next_weights()
    task automatic load_weights_to_buf(input string tag_prefix);
        integer step, r, c;
        logic [255:0] w_packed;
        w_packed = '0;
        for (r = 0; r < ROWS; r = r + 1)
            for (c = 0; c < COLS; c = c + 1)
                w_packed[(r*COLS + c)*DATA_W +: DATA_W] = test_w[r][c];
        sa_drv.set_weights(w_packed);
        sa_drv.weight_buf_en   = 1'b1;
        sa_drv.weight_shift_en = 1'b0;
        for (step = 0; step < ROWS; step = step + 1) begin
            sa_drv.next_weights();
            drive_cycle_from_drv($sformatf("%s_load_%0d", tag_prefix, step));
        end
        sa_drv.weight_buf_en = 1'b0;
    endtask

    // Pulse weight_shift_en to commit weight_buf -> weight_reg
    task automatic commit_weights(input string tag);
        sa_drv.weight_buf_en   = 1'b0;
        sa_drv.weight_shift_en = 1'b1;
        drive_cycle_from_drv(tag);
        sa_drv.weight_shift_en = 1'b0;
    endtask

    // Check probe_weight_buf / probe_weight_reg against test_w
    task automatic assert_weights_match(
        input logic  check_buf,
        input logic  check_reg,
        input string tag
    );
        integer r, c;
        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                if (check_buf) begin
                    assert (probe_weight_buf[r][c] === test_w[r][c])
                    else begin
                        $error("[%s] expected weight_buf[%0d][%0d]=%0d, got %0d",
                               tag, r, c, test_w[r][c], probe_weight_buf[r][c]);
                        err_count = err_count + 1;
                    end
                end
                if (check_reg) begin
                    assert (probe_weight_reg[r][c] === test_w[r][c])
                    else begin
                        $error("[%s] expected weight_reg[%0d][%0d]=%0d, got %0d",
                               tag, r, c, test_w[r][c], probe_weight_reg[r][c]);
                        err_count = err_count + 1;
                    end
                end
            end
        end
    endtask

    // Load test_a and test_b into sa_drv using packed 256-bit vectors
    task automatic load_inputs_to_drv();
        integer r, c;
        logic [255:0] a_packed, b_packed;
        a_packed = '0;
        b_packed = '0;
        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                a_packed[(r*COLS + c)*DATA_W +: DATA_W] = test_a[r][c];
                b_packed[(r*COLS + c)*DATA_W +: DATA_W] = test_b[r][c];
            end
        end
        sa_drv.set_activation_input(a_packed);
        sa_drv.set_bias_input(b_packed);
    endtask

    // Stream skewed activation_grid & bias_grid and verify C = A * W + B
    // With input-registered addend & activation, C[m][c] exits col c at cycle t = m + c + ROWS - 1
    task automatic stream_matmul_and_check(input string tag_prefix);
        integer m, r, c, t;
        logic signed [(2*DATA_W)-1:0] prod;
        logic signed [ACC_W-1:0]      acc;
        logic signed [ACC_W-1:0]      got_col;

        // Compute independent mathematical reference C[m][c] = sext(B[m][c]) + sum_r A[m][r]*W[r][c]
        for (m = 0; m < ROWS; m = m + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                acc = {{(ACC_W-DATA_W){test_b[m][c][DATA_W-1]}}, test_b[m][c]};
                for (r = 0; r < ROWS; r = r + 1) begin
                    prod = test_a[m][r] * test_w[r][c];
                    acc  = acc + {{(ACC_W-2*DATA_W){prod[2*DATA_W-1]}}, prod};
                end
                ref_c[m][c] = acc;
            end
        end

        sa_drv.weight_buf_en   = 1'b0;
        sa_drv.weight_shift_en = 1'b0;
        sa_drv.weight          = '0;

        for (t = 0; t < ROWS + COLS + ROWS - 2; t = t + 1) begin
            sa_drv.next_inputs();
            drive_cycle_from_drv($sformatf("%s_t%0d", tag_prefix, t));

            for (c = 0; c < COLS; c = c + 1) begin
                if ((t >= (c + ROWS - 1)) && ((t - c - ROWS + 1) < ROWS)) begin
                    m       = t - c - ROWS + 1;
                    got_col = dut_odat_result[c*ACC_W +: ACC_W];
                    assert (got_col === ref_c[m][c])
                    else begin
                        $error("[%s] C[%0d][%0d] mismatch: expected %0d, got %0d",
                               tag_prefix, m, c, ref_c[m][c], got_col);
                        err_count = err_count + 1;
                    end
                end
            end
        end
    endtask

    // Test scenario
    initial begin : main_test
        integer i, r, c;
        logic signed [DATA_W-1:0] w2       [0:ROWS-1][0:COLS-1];
        logic signed [DATA_W-1:0] w3       [0:ROWS-1][0:COLS-1];
        logic [255:0]             packed_tmp;
        logic [255:0]             act_packed;
        logic [255:0]             bias_packed;
        logic [255:0]             w_rand;
        logic [447:0]             act_grid_snap;
        logic [447:0]             bias_grid_snap;

        err_count                = 0;
        rst                      = 1'b1;
        dut_ictl_weight_buf_en   = 1'b0;
        dut_ictl_weight_shift_en = 1'b0;
        dut_idat_activation      = '0;
        dut_idat_weight          = '0;
        dut_idat_addend          = '0;

        sa_drv = new();

        if (ITERATION_COUNT <= 0) begin
            $fatal(2, "ITERATION_COUNT must be > 0");
        end

        // ---------------------------------------------------------------------
        // 1. Reset verification
        // ---------------------------------------------------------------------
        repeat (3) @(posedge clk);
        check_outputs("reset_active");
        @(negedge clk);
        rst = 1'b0;
        check_outputs("reset_release");

        // ---------------------------------------------------------------------
        // 2. Weight buffer operation tests
        //    - Serial load into weight_buf without disturbing weight_reg
        //    - Hold weight_buf when weight_buf_en == 0
        //    - Commit weight_buf -> weight_reg on weight_shift_en == 1
        //    - Double-buffer preload of W2 while W1 remains active
        //    - Simultaneous weight_buf_en == 1 & weight_shift_en == 1
        // ---------------------------------------------------------------------
        test_w[0][0] = 16'sd1;   test_w[0][1] = 16'sd2;   test_w[0][2] = -16'sd3;  test_w[0][3] = 16'sd4;
        test_w[1][0] = -16'sd5;  test_w[1][1] = 16'sd6;   test_w[1][2] = 16'sd7;   test_w[1][3] = -16'sd8;
        test_w[2][0] = 16'sd9;   test_w[2][1] = -16'sd10; test_w[2][2] = 16'sd11;  test_w[2][3] = 16'sd12;
        test_w[3][0] = -16'sd13; test_w[3][1] = 16'sd14;  test_w[3][2] = -16'sd15; test_w[3][3] = 16'sd16;

        // Drive non-zero activations and biases during weight_buf load;
        // weight_reg must stay 0 so MAC products stay 0.
        act_packed  = '0;
        bias_packed = '0;
        packed_tmp  = '0;
        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                act_packed[(r*COLS + c)*DATA_W +: DATA_W]  = 16'sd10;
                bias_packed[(r*COLS + c)*DATA_W +: DATA_W] = 16'sd25;
                packed_tmp[(r*COLS + c)*DATA_W +: DATA_W]  = test_w[r][c];
            end
        end
        sa_drv.set_activation_input(act_packed);
        sa_drv.set_bias_input(bias_packed);
        sa_drv.set_weights(packed_tmp);
        sa_drv.weight_buf_en   = 1'b1;
        sa_drv.weight_shift_en = 1'b0;

        for (i = 0; i < ROWS; i = i + 1) begin
            sa_drv.next_inputs();
            sa_drv.next_weights();
            drive_cycle_from_drv($sformatf("wbuf_w1_load_%0d", i));
        end
        assert_weights_match(1'b1, 1'b0, "wbuf_w1_loaded");

        // After 4 cycles (t=0..3), B[0][0]=25 has propagated to odat_result[0] (must equal 25, not 25+MAC)
        sa_drv.weight_buf_en = 1'b0;
        assert (dut_odat_result[0*ACC_W +: ACC_W] === 64'sd25)
        else begin
            $error("[wbuf_w1_isolated] weight_reg leaked before shift_en: col 0 got %0d",
                   dut_odat_result[0*ACC_W +: ACC_W]);
            err_count = err_count + 1;
        end

        // Hold check: drive new weights into driver while weight_buf_en == 0
        packed_tmp = '0;
        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                w2[r][c] = 16'sd100 + r*4 + c;
                packed_tmp[(r*COLS + c)*DATA_W +: DATA_W] = w2[r][c];
            end
        end

        sa_drv.set_weights(packed_tmp);
        sa_drv.weight_buf_en   = 1'b0;
        sa_drv.weight_shift_en = 1'b0;
        for (i = 0; i < 2; i = i + 1) begin
            sa_drv.next_weights();
            drive_cycle_from_drv($sformatf("wbuf_hold_%0d", i));
        end
        assert_weights_match(1'b1, 1'b0, "wbuf_w1_held");

        // Commit W1 -> weight_reg
        commit_weights("wbuf_commit_w1");
        assert_weights_match(1'b1, 1'b1, "wbuf_w1_committed");

        // Double-buffering: stream inputs against W1 while preloading W2 into weight_buf
        w2[0][0] = 16'sd20;  w2[0][1] = -16'sd1;  w2[0][2] = 16'sd2;  w2[0][3] = 16'sd3;
        w2[1][0] = 16'sd4;   w2[1][1] = 16'sd5;   w2[1][2] = -16'sd6; w2[1][3] = 16'sd7;
        w2[2][0] = -16'sd8;  w2[2][1] = 16'sd9;   w2[2][2] = 16'sd10; w2[2][3] = -16'sd11;
        w2[3][0] = 16'sd12;  w2[3][1] = -16'sd13; w2[3][2] = 16'sd14; w2[3][3] = 16'sd15;

        sa_drv.random_activation();
        sa_drv.random_bias();
        packed_tmp = '0;
        for (r = 0; r < ROWS; r = r + 1)
            for (c = 0; c < COLS; c = c + 1)
                packed_tmp[(r*COLS + c)*DATA_W +: DATA_W] = w2[r][c];
        sa_drv.set_weights(packed_tmp);
        sa_drv.weight_buf_en   = 1'b1;
        sa_drv.weight_shift_en = 1'b0;

        for (i = 0; i < ROWS; i = i + 1) begin
            sa_drv.next_inputs();
            sa_drv.next_weights();
            drive_cycle_from_drv($sformatf("dblbuf_preload_%0d", i));
            // Active weight_reg must remain W1 throughout preload
            assert_weights_match(1'b0, 1'b1, $sformatf("dblbuf_active_w1_%0d", i));
        end

        // Simultaneous weight_buf_en=1 & weight_shift_en=1:
        // weight_reg must latch W2, while row 0 weight_buf captures w3[3][*]
        packed_tmp = '0;
        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                w3[r][c] = 16'sd77 + r*4 + c;
                packed_tmp[(r*COLS + c)*DATA_W +: DATA_W] = w3[r][c];
            end
        end

        sa_drv.set_weights(packed_tmp);
        sa_drv.weight_buf_en   = 1'b1;
        sa_drv.weight_shift_en = 1'b1;
        sa_drv.next_weights();
        drive_cycle_from_drv("wbuf_simul_buf_shift");

        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                assert (probe_weight_reg[r][c] === w2[r][c])
                else begin
                    $error("[wbuf_simul] weight_reg[%0d][%0d] expected %0d, got %0d",
                           r, c, w2[r][c], probe_weight_reg[r][c]);
                    err_count = err_count + 1;
                end
            end
        end
        for (c = 0; c < COLS; c = c + 1) begin
            assert (probe_weight_buf[0][c] === w3[3][c])
            else begin
                $error("[wbuf_simul] weight_buf[0][%0d] expected %0d, got %0d",
                       c, w3[3][c], probe_weight_buf[0][c]);
                err_count = err_count + 1;
            end
        end

        // Flush activation & psum pipelines before matmul tests
        sa_drv.reset();
        repeat (ROWS + COLS) drive_cycle_from_drv("flush_before_matmul");

        // ---------------------------------------------------------------------
        // 3a. Directed 4x4 matmul with signed per-element bias matrix
        // ---------------------------------------------------------------------
        test_w[0][0] = 16'sd2;   test_w[0][1] = -16'sd1; test_w[0][2] = 16'sd3;  test_w[0][3] = 16'sd0;
        test_w[1][0] = 16'sd4;   test_w[1][1] = 16'sd5;  test_w[1][2] = -16'sd2; test_w[1][3] = 16'sd1;
        test_w[2][0] = -16'sd3;  test_w[2][1] = 16'sd2;  test_w[2][2] = 16'sd1;  test_w[2][3] = -16'sd4;
        test_w[3][0] = 16'sd1;   test_w[3][1] = -16'sd3; test_w[3][2] = 16'sd4;  test_w[3][3] = 16'sd2;

        test_a[0][0] = 16'sd1;   test_a[0][1] = 16'sd2;  test_a[0][2] = 16'sd3;  test_a[0][3] = 16'sd4;
        test_a[1][0] = -16'sd2;  test_a[1][1] = 16'sd0;  test_a[1][2] = 16'sd5;  test_a[1][3] = -16'sd1;
        test_a[2][0] = 16'sd7;   test_a[2][1] = -16'sd4; test_a[2][2] = 16'sd2;  test_a[2][3] = 16'sd3;
        test_a[3][0] = -16'sd3;  test_a[3][1] = -16'sd6; test_a[3][2] = -16'sd1; test_a[3][3] = 16'sd8;

        test_b[0][0] = 16'sd10;  test_b[0][1] = -16'sd5;  test_b[0][2] = 16'sd100; test_b[0][3] = -16'sd25;
        test_b[1][0] = -16'sd1;  test_b[1][1] = 16'sd12;  test_b[1][2] = -16'sd40; test_b[1][3] = 16'sd7;
        test_b[2][0] = 16'sd0;   test_b[2][1] = 16'sd33;  test_b[2][2] = 16'sd8;   test_b[2][3] = -16'sd99;
        test_b[3][0] = 16'sd50;  test_b[3][1] = -16'sd18; test_b[3][2] = 16'sd21;  test_b[3][3] = 16'sd64;

        load_weights_to_buf("directed_mm");
        commit_weights("directed_mm_commit");
        load_inputs_to_drv();
        stream_matmul_and_check("directed_mm");

        // ---------------------------------------------------------------------
        // 3b. Signed extreme 4x4 matmul with bias (64-bit accumulation & sext)
        // ---------------------------------------------------------------------
        for (r = 0; r < ROWS; r = r + 1) begin
            for (c = 0; c < COLS; c = c + 1) begin
                test_w[r][c] = (c[0] == 1'b0) ? -16'sd32768 : 16'sd32767;
                test_a[r][c] = (r[0] == 1'b0) ? -16'sd32768 : 16'sd32767;
                test_b[r][c] = ((r + c) % 2 == 0) ? -16'sd32768 : 16'sd32767;
            end
        end

        load_weights_to_buf("extreme_mm");
        commit_weights("extreme_mm_commit");
        load_inputs_to_drv();
        stream_matmul_and_check("extreme_mm");

        // ---------------------------------------------------------------------
        // 3c. Randomized matmul-with-bias trials using random_matrix/activation/bias
        // ---------------------------------------------------------------------
        for (i = 0; i < ITERATION_COUNT; i = i + 1) begin
            w_rand = sa_drv.random_matrix();
            for (r = 0; r < ROWS; r = r + 1)
                for (c = 0; c < COLS; c = c + 1)
                    test_w[r][c] = w_rand[(r*COLS + c)*DATA_W +: DATA_W];
            load_weights_to_buf($sformatf("rand_mm_%0d", i));
            commit_weights($sformatf("rand_mm_%0d_commit", i));

            sa_drv.random_activation();
            sa_drv.random_bias();

            // Capture generated matrices from skewed driver grids for reference
            act_grid_snap  = sa_drv.activation_grid;
            bias_grid_snap = sa_drv.bias_grid;
            for (r = 0; r < ROWS; r = r + 1) begin
                for (c = 0; c < COLS; c = c + 1) begin
                    test_a[r][c] = act_grid_snap[(c*7 + (6 - r - c))*DATA_W +: DATA_W];
                    test_b[r][c] = bias_grid_snap[(c*7 + (6 - r - c))*DATA_W +: DATA_W];
                end
            end

            stream_matmul_and_check($sformatf("rand_mm_%0d", i));
        end

        // ---------------------------------------------------------------------
        // 4. Mid-run reset check
        // ---------------------------------------------------------------------
        @(negedge clk);
        rst             = 1'b1;
        dut_idat_addend = '0;
        #1;
        check_outputs("mid_run_reset");

        if (err_count == 0) begin
            $display("tb_systolic_array PASSED (%0d randomized matmul-with-bias trials)",
                     ITERATION_COUNT);
        end else begin
            $fatal(1, "tb_systolic_array FAILED with %0d error(s)", err_count);
        end

        $finish(0);
    end

    // DUT instantiation
    systolic_array #(
        .ROWS   (ROWS),
        .COLS   (COLS),
        .DATA_W (DATA_W),
        .ACC_W  (ACC_W)
    ) dut (
        .ick_sa_clk           (clk),
        .ictl_sa_rst          (rst),
        .ictl_weight_buf_en   (dut_ictl_weight_buf_en),
        .ictl_weight_shift_en (dut_ictl_weight_shift_en),
        .idat_activation      (dut_idat_activation),
        .idat_weight          (dut_idat_weight),
        .idat_addend          (dut_idat_addend),
        .odat_result          (dut_odat_result)
    );

endmodule
`default_nettype wire

