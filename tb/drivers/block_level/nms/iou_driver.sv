class iou_driver;
    bit [41:0] box_a;
    bit [41:0] box_b;
    bit [20:0] area_a;
    bit [20:0] area_b;
    bit [7:0] iou_thr;
    bit mul_external;
    bit [10:0] mul_a;
    bit [11:0] mul_b;

    function void drive_values();
        bit [1:0] [41:0] next_box;
        bit [1:0] [20:0] next_area;
        bit [7:0] next_iou_thr;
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

        next_iou_thr = $urandom_range(255, 0);
        next_mul_external = $urandom_range(1, 0);
        next_mul_a = $urandom_range(2047, 0);
        next_mul_b = $urandom_range(4095, 0);

        this.box_a = next_box[0];
        this.box_b = next_box[1];
        this.area_a = next_area[0];
        this.area_b = next_area[1];
        this.iou_thr = next_iou_thr;
        this.mul_external = next_mul_external;
        this.mul_a = next_mul_a;
        this.mul_b = next_mul_b;
    endfunction
endclass
