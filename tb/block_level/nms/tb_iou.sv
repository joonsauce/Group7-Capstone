`timescale 1ns / 1ps
`default_nettype none

module tb_iou #(
    parameter integer ITERATION_COUNT = 100,
    parameter integer RANDOM_SEED = 1
);
    `include "iou_driver.sv"

    localparam time TIMEOUT = 300000;
    localparam CLK_PERIOD = 10;
    localparam MAX_ERRORS = 10;
    localparam CLASS_COUNT = 128;

    int error_count = 0;
    longint unsigned progress_count = 0;

    logic clk = 1'b0;
    logic [41:0] dut_box_a = '0;
    logic [41:0] dut_box_b = '0;
    logic [20:0] dut_area_a = '0;
    logic [20:0] dut_area_b = '0;
    logic [7:0] dut_iou_thr = '0;
    logic dut_mul_external = 1'b0;
    logic [10:0] dut_mul_a = '0;
    logic [11:0] dut_mul_b = '0;
    wire dut_overlap;
    wire [22:0] dut_mul_product;

    bit expected_overlap;
    bit [22:0] expected_mul_product;
    bit class_seen [0:CLASS_COUNT-1];
    bit [41:0] previous_box [0:CLASS_COUNT-1];
    bit [20:0] previous_area [0:CLASS_COUNT-1];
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
                $fatal(1, "IoU scenario stalled after %0d cycles", progress_count);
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

    // Clock logic
    always #(CLK_PERIOD / 2) begin
        clk = ~clk;
    end

    function [41:0] pack_box(
        input bit [10:0] x_min,
        input bit [9:0] y_min,
        input bit [10:0] x_max,
        input bit [9:0] y_max
    );
        pack_box = {x_min, y_min, x_max, y_max};
    endfunction

    function [20:0] box_area(input bit [41:0] box);
        int unsigned width;
        int unsigned height;

        width = box[20:10] - box[41:31];
        height = box[9:0] - box[30:21];
        box_area = width * height;
    endfunction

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
        longint unsigned external_a;
        longint unsigned external_b;

        if (dut_mul_external) begin
            external_a = dut_mul_a;
            external_b = dut_mul_b;
            expected_mul_product = external_a * external_b;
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

            area_a = (a_x_max - a_x_min) * (a_y_max - a_y_min);
            area_b = (b_x_max - b_x_min) * (b_y_max - b_y_min);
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
            intersection = common_width * common_height;
            union_area = area_a + area_b - intersection;

            assert((dut_area_a == area_a) && (dut_area_b == area_b))
            else begin
                error_count = error_count + 1;
                $error("%s row=%0d box_a=%h box_b=%h thr=%0d: expected areas %0d and %0d, got %0d and %0d",
                       phase, row, dut_box_a, dut_box_b, dut_iou_thr, area_a, area_b, dut_area_a, dut_area_b);
            end
            assert(union_area > 0)
            else begin
                error_count = error_count + 1;
                $error("%s row=%0d box_a=%h area_a=%0d box_b=%h area_b=%0d thr=%0d: expected positive union, got %0d",
                       phase, row, dut_box_a, dut_area_a, dut_box_b, dut_area_b, dut_iou_thr, union_area);
            end

            expected_mul_product = intersection[22:0];
            expected_overlap = 1'b0;
            if (union_area > 0) begin
                scaled_intersection = 64'sd256 * intersection;
                quotient = scaled_intersection / union_area;
                remainder = scaled_intersection % union_area;
                threshold = dut_iou_thr;
                expected_overlap = (quotient > threshold) || ((quotient == threshold) && (remainder != 0));
            end
        end
    endfunction

    function void check_outputs(input string phase, input longint unsigned row, input string sample);
        assert(dut_mul_product == expected_mul_product)
        else begin
            error_count = error_count + 1;
            if (dut_mul_external) begin
                $error("%s row=%0d %s mul_a=%0d mul_b=%0d: expected mul_product=%0d, got %0d",
                       phase, row, sample, dut_mul_a, dut_mul_b, expected_mul_product, dut_mul_product);
            end
            else begin
                $error("%s row=%0d %s box_a=%h area_a=%0d box_b=%h area_b=%0d thr=%0d: expected mul_product=%0d, got %0d",
                       phase, row, sample, dut_box_a, dut_area_a, dut_box_b, dut_area_b,
                       dut_iou_thr, expected_mul_product, dut_mul_product);
            end
        end
        if (!dut_mul_external) begin
            assert(dut_overlap == expected_overlap)
            else begin
                error_count = error_count + 1;
                $error("%s row=%0d %s box_a=%h area_a=%0d box_b=%h area_b=%0d thr=%0d: expected overlap=%b, got %b",
                       phase, row, sample, dut_box_a, dut_area_a, dut_box_b, dut_area_b,
                       dut_iou_thr, expected_overlap, dut_overlap);
            end
        end
    endfunction

    // Return -1 for an empty, nondecimal or out-of-range value
    function int parse_decimal(input string token, input int limit);
        int value;
        bit [7:0] digit;

        if (token.len() == 0) begin
            return -1;
        end
        value = 0;
        for (int i = 0; i < token.len(); i++) begin
            digit = token[i];
            if (digit < "0" || digit > "9") begin
                return -1;
            end
            value = value * 10 + (digit - "0");
            if (value > limit) begin
                return -1;
            end
        end
        return value;
    endfunction

    // Scenario
    initial begin
        int seed;
        bit replay_enabled;
        bit [7:0] replay_threshold;
        int threshold_value;
        string threshold_token;
        string vector_path;

        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end

        iou_drv = new();
        seed = RANDOM_SEED;
        seed = $urandom(seed);
        $display("IoU random seed %0d", RANDOM_SEED);

        replay_enabled = $value$plusargs("IOU_VECTORS=%s", vector_path);
        if (replay_enabled && vector_path.len() == 0) begin
            $fatal(1, "+IOU_VECTORS requires a nonempty path");
        end
        replay_threshold = 8'd128;
        if ($value$plusargs("IOU_THR=%s", threshold_token)) begin
            threshold_value = parse_decimal(threshold_token, 255);
            if (threshold_value < 0) begin
                $fatal(1, "+IOU_THR requires a decimal value in 0..255, got '%s'", threshold_token);
            end
            replay_threshold = threshold_value[7:0];
        end

        for (longint unsigned row = 1; row <= ITERATION_COUNT; row++) begin
            @(negedge clk);
            progress_count = progress_count + 1;
            iou_drv.drive_values();
            dut_box_a = iou_drv.box_a;
            dut_box_b = iou_drv.box_b;
            dut_area_a = iou_drv.area_a;
            dut_area_b = iou_drv.area_b;
            dut_iou_thr = iou_drv.iou_thr;
            dut_mul_external = iou_drv.mul_external;
            dut_mul_a = iou_drv.mul_a;
            dut_mul_b = iou_drv.mul_b;

            set_expected("random", row);
            #0.1;
            check_outputs("random", row, "after drive");

            @(posedge clk);
            #0.1;
            check_outputs("random", row, "after capture edge");
        end

        if (replay_enabled) begin
            longint unsigned candidate_count;
            longint unsigned replay_pair_count;
            string replay_name;
            int vector_file;
            int chars_read;
            string vector_line;
            string vector_error;
            string x_min_token;
            string y_min_token;
            string x_max_token;
            string y_max_token;
            string score_token;
            string class_token;
            string extra_token;
            int x_min;
            int y_min;
            int x_max;
            int y_max;
            int score;
            int candidate_class;
            bit [41:0] candidate_box;
            bit [20:0] candidate_area;

            vector_file = $fopen(vector_path, "r");
            if (vector_file == 0) begin
                $fatal(1, "%s row 1: could not open candidate file", vector_path);
            end
            for (int i = 0; i < CLASS_COUNT; i++) begin
                class_seen[i] = 1'b0;
            end
            candidate_count = 0;
            replay_pair_count = 0;
            replay_name = $sformatf("replay '%s'", vector_path);

            for (longint unsigned row = 1; !$feof(vector_file); row++) begin
                @(negedge clk);
                progress_count = progress_count + 1;
                dut_mul_external = 1'b0;
                dut_iou_thr = replay_threshold;
                dut_mul_a = '0;
                dut_mul_b = '0;

                chars_read = $fgets(vector_line, vector_file);
                if ($ferror(vector_file, vector_error) != 0) begin
                    $fclose(vector_file);
                    $fatal(1, "%s row %0d: could not read candidate (%s)",
                           vector_path, row, vector_error);
                end
                if (chars_read == 0) begin
                    if (!$feof(vector_file)) begin
                        $fclose(vector_file);
                        $fatal(1, "%s row %0d: could not read candidate", vector_path, row);
                    end
                end
                else begin
                    if ($sscanf(vector_line, "%s %s %s %s %s %s %s",
                                x_min_token, y_min_token, x_max_token, y_max_token,
                                score_token, class_token, extra_token) != 6) begin
                        $fclose(vector_file);
                        $fatal(1, "%s row %0d: expected x_min y_min x_max y_max score cls", vector_path, row);
                    end
                    x_min = parse_decimal(x_min_token, 2047);
                    y_min = parse_decimal(y_min_token, 1023);
                    x_max = parse_decimal(x_max_token, 2047);
                    y_max = parse_decimal(y_max_token, 1023);
                    score = parse_decimal(score_token, 255);
                    candidate_class = parse_decimal(class_token, 127);
                    if (x_min < 0 || y_min < 0 || x_max < 0 || y_max < 0 ||
                        score < 0 || candidate_class < 0) begin
                        $fclose(vector_file);
                        $fatal(1, "%s row %0d: expected unsigned decimal coordinates, score and class in range",
                               vector_path, row);
                    end
                    if (x_min > x_max || y_min > y_max) begin
                        $fclose(vector_file);
                        $fatal(1, "%s row %0d: box corners must be ordered", vector_path, row);
                    end

                    candidate_count = candidate_count + 1;
                    candidate_box = pack_box(x_min[10:0], y_min[9:0], x_max[10:0], y_max[9:0]);
                    candidate_area = box_area(candidate_box);
                    if (class_seen[candidate_class] &&
                        (previous_area[candidate_class] > 0 || candidate_area > 0)) begin
                        dut_box_a = previous_box[candidate_class];
                        dut_box_b = candidate_box;
                        dut_area_a = previous_area[candidate_class];
                        dut_area_b = candidate_area;
                        replay_pair_count = replay_pair_count + 1;

                        set_expected(replay_name, row);
                        #0.1;
                        check_outputs(replay_name, row, "after drive");

                        @(posedge clk);
                        #0.1;
                        check_outputs(replay_name, row, "after capture edge");
                    end
                    class_seen[candidate_class] = 1'b1;
                    previous_box[candidate_class] = candidate_box;
                    previous_area[candidate_class] = candidate_area;
                end
            end
            $fclose(vector_file);
            $display("IoU compiler replay '%s' threshold=%0d candidates=%0d pairs=%0d",
                     vector_path, replay_threshold, candidate_count, replay_pair_count);
        end
        else begin
            $display("IoU compiler replay skipped");
        end

        assert(error_count == 0)
        else begin
            $fatal(1, "IoU test expected 0 errors, got %0d", error_count);
        end
        $finish(2);
    end

    // DUT instantiation
    iou dut (
        .box_a(dut_box_a),
        .box_b(dut_box_b),
        .area_a(dut_area_a),
        .area_b(dut_area_b),
        .iou_thr(dut_iou_thr),
        .mul_external(dut_mul_external),
        .mul_a(dut_mul_a),
        .mul_b(dut_mul_b),
        .overlap(dut_overlap),
        .mul_product(dut_mul_product)
    );
endmodule
`default_nettype wire
