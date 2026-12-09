`timescale 1ns / 1ps
`default_nettype none

module tb_iou #(
    parameter integer ITERATION_COUNT = 100,
    parameter integer RANDOM_SEED = 1
);
    `include "iou_driver.sv"

    localparam time TIMEOUT = 300000;
    localparam MAX_ERRORS = 10;
    localparam DIRECTED_COUNT = 20;

    int error_count = 0;
    longint unsigned progress_count = 0;

    logic dut_pair_vld;
    logic [41:0] dut_box_a;
    logic [41:0] dut_box_b;
    logic [20:0] dut_area_a;
    logic [20:0] dut_area_b;
    logic [7:0] dut_iou_thr_s;
    logic dut_mul_external;
    logic [10:0] dut_mul_a;
    logic [11:0] dut_mul_b;
    wire dut_ovl_vld;
    wire dut_overlap;
    wire [22:0] dut_mul_product;

    bit expected_overlap;
    bit [22:0] expected_mul_product;
    longint unsigned expected_mul_a;
    longint unsigned expected_mul_b;
    iou_driver iou_drv;

// File dump settings
`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_iou.vcd");
        $dumpvars(0, tb_iou);
    end
`endif // WAVE_DUMP

    // End after timeout if the scenario stops advancing
    initial begin
        longint unsigned previous_progress;

        previous_progress = progress_count;
        forever begin
            #TIMEOUT;
            if (progress_count == previous_progress) begin
                $fatal(1, "IoU scenario stalled after %0d transactions", progress_count);
            end
            previous_progress = progress_count;
        end
    end

    // End if error count reached
    initial begin
        forever begin
            #1;
            if (error_count >= MAX_ERRORS) begin
                $fatal(1, "IoU reached the error limit (%0d)", MAX_ERRORS);
            end
        end
    end

    function void set_expected(input string phase, input longint unsigned row);
        longint a_x_min;
        longint a_y_min;
        longint a_x_max;
        longint a_y_max;
        longint b_x_min;
        longint b_y_min;
        longint b_x_max;
        longint b_y_max;
        longint area_a;
        longint area_b;
        longint common_width;
        longint common_height;
        longint intersection;
        longint union_area;
        longint scaled_intersection;
        longint quotient;
        longint remainder;
        longint threshold;

        expected_overlap = 1'b0;
        if (dut_mul_external) begin
            expected_mul_a = dut_mul_a;
            expected_mul_b = dut_mul_b;
            expected_mul_product = expected_mul_a * expected_mul_b;
        end
        else begin
            // Widen unsigned coordinates before subtracting signed extents
            a_x_min = dut_box_a[41:31];
            a_y_min = dut_box_a[30:21];
            a_x_max = dut_box_a[20:10];
            a_y_max = dut_box_a[9:0];
            b_x_min = dut_box_b[41:31];
            b_y_min = dut_box_b[30:21];
            b_x_max = dut_box_b[20:10];
            b_y_max = dut_box_b[9:0];

            common_width = ((a_x_max < b_x_max) ? a_x_max : b_x_max)
                         - ((a_x_min > b_x_min) ? a_x_min : b_x_min);
            common_height = ((a_y_max < b_y_max) ? a_y_max : b_y_max)
                          - ((a_y_min > b_y_min) ? a_y_min : b_y_min);
            if (common_width < 0) begin
                common_width = 0;
            end
            if (common_height < 0) begin
                common_height = 0;
            end
            expected_mul_a = common_width;
            expected_mul_b = common_height;
            intersection = common_width * common_height;
            expected_mul_product = intersection[22:0];

            if (dut_pair_vld) begin
                area_a = (a_x_max - a_x_min) * (a_y_max - a_y_min);
                area_b = (b_x_max - b_x_min) * (b_y_max - b_y_min);
                union_area = area_a + area_b - intersection;

                assert((dut_area_a == area_a) && (dut_area_b == area_b))
                else begin
                    error_count = error_count + 1;
                    $error("%s row=%0d box_a=%h box_b=%h thr=%0d: expected areas %0d and %0d, got %0d and %0d",
                           phase, row, dut_box_a, dut_box_b, dut_iou_thr_s, area_a, area_b, dut_area_a, dut_area_b);
                end
                assert(union_area > 0)
                else begin
                    error_count = error_count + 1;
                    $error("%s row=%0d box_a=%h area_a=%0d box_b=%h area_b=%0d thr=%0d: expected positive union, got %0d",
                           phase, row, dut_box_a, dut_area_a, dut_box_b, dut_area_b, dut_iou_thr_s, union_area);
                end

                if (union_area > 0) begin
                    scaled_intersection = 64'sd256 * intersection;
                    quotient = scaled_intersection / union_area;
                    remainder = scaled_intersection % union_area;
                    threshold = dut_iou_thr_s;
                    expected_overlap = (quotient > threshold) || ((quotient == threshold) && (remainder != 0));
                end
            end
        end
    endfunction

    // Check all combinational outputs after the current inputs have settled
    task check_transaction(input string phase, input longint unsigned row);
        iou_drv.drive_inputs(
            dut_pair_vld, dut_box_a, dut_box_b, dut_area_a, dut_area_b,
            dut_iou_thr_s, dut_mul_external, dut_mul_a, dut_mul_b
        );
        #0.1;

        assert((dut_pair_vld && dut_mul_external) === 1'b0)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d: pair_vld=%b and mul_external=%b are mutually exclusive",
                   phase, row, dut_pair_vld, dut_mul_external);
        end
        set_expected(phase, row);

        assert(dut_ovl_vld === dut_pair_vld)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d: expected ovl_vld=%b, got %b", phase, row, dut_pair_vld, dut_ovl_vld);
        end
        if (dut_pair_vld) begin
            assert(dut_overlap === expected_overlap)
            else begin
                error_count = error_count + 1;
                $error("%s row=%0d: expected overlap=%b, got %b", phase, row, expected_overlap, dut_overlap);
            end
        end
        assert(dut_mul_product === expected_mul_product)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d mul_external=%b operand_a=%0d operand_b=%0d: expected mul_product=%0d, got %0d",
                   phase, row, dut_mul_external, expected_mul_a, expected_mul_b,
                   expected_mul_product, dut_mul_product);
        end

        progress_count = progress_count + 1;
    endtask

    // Scenario
    initial begin
        int seed;

        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end

        iou_drv = new();
        seed = RANDOM_SEED;
        seed = $urandom(seed);
        $display("IoU random seed %0d", RANDOM_SEED);

        iou_drv.drive_idle();
        check_transaction("startup", 0);
        for (longint unsigned row = 1; row <= DIRECTED_COUNT; row++) begin
            iou_drv.drive_directed(row);
            check_transaction("directed", row);
        end

        for (longint unsigned row = 1; row <= ITERATION_COUNT; row++) begin
            iou_drv.drive_values();
            check_transaction("random", row);
        end

        iou_drv.drive_idle();
        check_transaction("final idle", 1);

        assert(error_count == 0)
        else begin
            $fatal(1, "IoU test expected 0 errors, got %0d", error_count);
        end
        $finish(2);
    end

    // DUT instantiation
    iou dut (
        .pair_vld(dut_pair_vld),
        .box_a(dut_box_a),
        .box_b(dut_box_b),
        .area_a(dut_area_a),
        .area_b(dut_area_b),
        .iou_thr_s(dut_iou_thr_s),
        .mul_external(dut_mul_external),
        .mul_a(dut_mul_a),
        .mul_b(dut_mul_b),
        .ovl_vld(dut_ovl_vld),
        .overlap(dut_overlap),
        .mul_product(dut_mul_product)
    );
endmodule
`default_nettype wire
