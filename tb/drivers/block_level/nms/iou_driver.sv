class iou_driver;
    bit pair_vld;
    bit [41:0] box_a;
    bit [41:0] box_b;
    bit [20:0] area_a;
    bit [20:0] area_b;
    bit [7:0] iou_thr_s;
    bit mul_external;
    bit [10:0] mul_a;
    bit [11:0] mul_b;

    function void drive_values();
        bit [1:0] [41:0] next_box;
        bit [1:0] [20:0] next_area;
        bit [7:0] next_iou_thr_s;
        bit next_mul_external;
        bit [10:0] next_mul_a;
        bit [11:0] next_mul_b;
        bit [10:0] x_min;
        bit [9:0] y_min;
        bit [10:0] x_max;
        bit [9:0] y_max;
        int unsigned width;
        int unsigned height;

        for (int i = 0; i < 2; i++) begin
            x_min = $urandom_range(2046, 0);
            y_min = $urandom_range(1022, 0);
            x_max = $urandom_range(2047, x_min + 1);
            y_max = $urandom_range(1023, y_min + 1);

            width = {21'd0, x_max} - {21'd0, x_min};
            height = {22'd0, y_max} - {22'd0, y_min};
            next_box[i] = {x_min, y_min, x_max, y_max};
            next_area[i] = width * height;
        end

        next_iou_thr_s = $urandom_range(255, 0);
        next_mul_external = $urandom_range(1, 0);
        next_mul_a = $urandom_range(2047, 0);
        next_mul_b = $urandom_range(4095, 0);

        this.pair_vld = !next_mul_external;
        this.box_a = next_box[0];
        this.box_b = next_box[1];
        this.area_a = next_area[0];
        this.area_b = next_area[1];
        this.iou_thr_s = next_iou_thr_s;
        this.mul_external = next_mul_external;
        this.mul_a = next_mul_a;
        this.mul_b = next_mul_b;
    endfunction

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

    function void drive_internal(
        input bit next_pair_vld,
        input bit [41:0] next_box_a,
        input bit [41:0] next_box_b,
        input bit [7:0] next_iou_thr_s
    );
        this.pair_vld = next_pair_vld;
        this.box_a = next_box_a;
        this.box_b = next_box_b;
        this.area_a = this.box_area(next_box_a);
        this.area_b = this.box_area(next_box_b);
        this.iou_thr_s = next_iou_thr_s;
        this.mul_external = 1'b0;
        this.mul_a = '0;
        this.mul_b = '0;
    endfunction

    function void drive_external(input bit [10:0] next_mul_a, input bit [11:0] next_mul_b);
        this.pair_vld = 1'b0;
        this.mul_external = 1'b1;
        this.mul_a = next_mul_a;
        this.mul_b = next_mul_b;
    endfunction

    function void drive_idle();
        this.drive_internal(1'b0, '0, '0, '0);
    endfunction

    function void drive_directed(input longint unsigned row);
        bit [41:0] half_box_a;
        bit [41:0] half_box_b;
        bit [41:0] fraction_box_a;
        bit [41:0] fraction_box_b;
        bit [41:0] maximum_box;

        half_box_a = this.pack_box(11'd0, 10'd0, 11'd4, 10'd2);
        half_box_b = this.pack_box(11'd0, 10'd0, 11'd2, 10'd2);
        fraction_box_a = this.pack_box(11'd0, 10'd0, 11'd3, 10'd1);
        fraction_box_b = this.pack_box(11'd0, 10'd0, 11'd1, 10'd1);
        maximum_box = this.pack_box(11'd0, 10'd0, 11'd2047, 10'd1023);

        case (row)
            // Half overlap, then the same boxes in reverse order
            1: this.drive_internal(1'b1, half_box_a, half_box_b, 8'd127);
            2: this.drive_internal(1'b1, half_box_a, half_box_b, 8'd128);
            3: this.drive_internal(1'b1, half_box_a, half_box_b, 8'd129);
            4: this.drive_internal(1'b1, half_box_b, half_box_a, 8'd127);

            // One-third overlap with a nonzero remainder
            5: this.drive_internal(1'b1, fraction_box_a, fraction_box_b, 8'd85);
            6: this.drive_internal(1'b1, fraction_box_a, fraction_box_b, 8'd86);

            // Touch an edge, touch a corner, separate on x, then separate on y
            7: this.drive_internal(1'b1, half_box_a, this.pack_box(11'd4, 10'd0, 11'd8, 10'd2), 8'd0);
            8: this.drive_internal(1'b1, half_box_a, this.pack_box(11'd4, 10'd2, 11'd8, 10'd4), 8'd0);
            9: this.drive_internal(1'b1, half_box_a, this.pack_box(11'd2046, 10'd0, 11'd2047, 10'd2), 8'd0);
            10: this.drive_internal(1'b1, half_box_a, this.pack_box(11'd0, 10'd1022, 11'd4, 10'd1023), 8'd0);
            11: this.drive_internal(1'b1, half_box_a, half_box_b, 8'd0);

            // Maximum area, alternating decisions and an internal bubble with different inputs
            12: this.drive_internal(1'b1, maximum_box, maximum_box, 8'd255);
            13: this.drive_internal(1'b1, half_box_a, half_box_b, 8'd128);
            14: this.drive_internal(1'b1, fraction_box_a, fraction_box_b, 8'd85);
            15: this.drive_internal(1'b0, half_box_a, half_box_b, 8'd255);

            // Switch directly from a valid pair to external multiplication, then back
            16: this.drive_internal(1'b1, half_box_a, half_box_b, 8'd127);
            17: this.drive_external(11'd0, 12'd4095);
            18: this.drive_external(11'd2047, 12'd1023);
            19: this.drive_external(11'd2047, 12'd4095);
            20: this.drive_internal(1'b1, fraction_box_a, fraction_box_b, 8'd86);
        endcase
    endfunction

    task drive_inputs(
        output logic dut_pair_vld,
        output logic [41:0] dut_box_a,
        output logic [41:0] dut_box_b,
        output logic [20:0] dut_area_a,
        output logic [20:0] dut_area_b,
        output logic [7:0] dut_iou_thr_s,
        output logic dut_mul_external,
        output logic [10:0] dut_mul_a,
        output logic [11:0] dut_mul_b
    );
        dut_pair_vld = this.pair_vld;
        dut_box_a = this.box_a;
        dut_box_b = this.box_b;
        dut_area_a = this.area_a;
        dut_area_b = this.area_b;
        dut_iou_thr_s = this.iou_thr_s;
        dut_mul_external = this.mul_external;
        dut_mul_a = this.mul_a;
        dut_mul_b = this.mul_b;
    endtask
endclass
