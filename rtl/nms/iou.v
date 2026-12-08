module iou (
    input pair_vld,
    input [41:0] box_a,
    input [41:0] box_b,
    input [20:0] area_a,
    input [20:0] area_b,
    input [7:0] iou_thr_s,
    input mul_external,
    input [10:0] mul_a,
    input [11:0] mul_b,
    output ovl_vld,
    output overlap,
    output [22:0] mul_product
);

    wire [10:0] a_x_min;
    wire [9:0] a_y_min;
    wire [10:0] a_x_max;
    wire [9:0] a_y_max;
    wire [10:0] b_x_min;
    wire [9:0] b_y_min;
    wire [10:0] b_x_max;
    wire [9:0] b_y_max;

    wire [10:0] ix_min;
    wire [9:0] iy_min;
    wire [10:0] ix_max;
    wire [9:0] iy_max;
    wire [10:0] overlap_width;
    wire [9:0] overlap_height;

    wire [10:0] selected_mul_a;
    wire [11:0] selected_mul_b;
    wire [20:0] intersection;

    wire [21:0] area_sum;
    wire [21:0] union_area;
    wire [28:0] shifted_intersection;
    wire [29:0] threshold_product;

    assign a_x_min = box_a[41:31];
    assign a_y_min = box_a[30:21];
    assign a_x_max = box_a[20:10];
    assign a_y_max = box_a[9:0];
    assign b_x_min = box_b[41:31];
    assign b_y_min = box_b[30:21];
    assign b_x_max = box_b[20:10];
    assign b_y_max = box_b[9:0];

    assign ix_min = a_x_min > b_x_min ? a_x_min : b_x_min;
    assign iy_min = a_y_min > b_y_min ? a_y_min : b_y_min;
    assign ix_max = a_x_max < b_x_max ? a_x_max : b_x_max;
    assign iy_max = a_y_max < b_y_max ? a_y_max : b_y_max;
    assign overlap_width = ix_max > ix_min ? ix_max - ix_min : 11'd0;
    assign overlap_height = iy_max > iy_min ? iy_max - iy_min : 10'd0;

    assign selected_mul_a = mul_external ? mul_a : overlap_width;
    assign selected_mul_b = mul_external ? mul_b : {2'b00, overlap_height};
    assign mul_product = selected_mul_a * selected_mul_b;
    assign intersection = mul_product[20:0];

    assign area_sum = {1'b0, area_a} + {1'b0, area_b};
    assign union_area = area_sum - {1'b0, intersection};
    assign shifted_intersection = {intersection, 8'b0};
    assign threshold_product = iou_thr_s * union_area;

    assign ovl_vld = pair_vld;
    assign overlap = {1'b0, shifted_intersection} > threshold_product;

endmodule
