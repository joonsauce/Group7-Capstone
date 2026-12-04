class top_k_driver;
    bit cand_req;
    bit [41:0] cand_box;
    bit [7:0] cand_score;
    bit [6:0] cand_cls;
    bit [9:0] rd_rank;

    function void drive_values();
        bit next_cand_req;
        bit [41:0] next_cand_box;
        bit [7:0] next_cand_score;
        bit [6:0] next_cand_cls;
        bit [1:0] [4:0] next_rd_rank;
        bit [10:0] x_0;
        bit [10:0] x_1;
        bit [9:0] y_0;
        bit [9:0] y_1;
        bit [10:0] x_min;
        bit [10:0] x_max;
        bit [9:0] y_min;
        bit [9:0] y_max;

        x_0 = $urandom_range(2047, 0);
        x_1 = $urandom_range(2047, 0);
        y_0 = $urandom_range(1023, 0);
        y_1 = $urandom_range(1023, 0);

        x_min = (x_0 <= x_1) ? x_0 : x_1;
        x_max = (x_0 <= x_1) ? x_1 : x_0;
        y_min = (y_0 <= y_1) ? y_0 : y_1;
        y_max = (y_0 <= y_1) ? y_1 : y_0;

        next_cand_req = $urandom_range(1, 0);
        next_cand_box = {x_min, y_min, x_max, y_max};
        next_cand_score = $urandom_range(255, 0);
        next_cand_cls = $urandom_range(127, 0);
        next_rd_rank[0] = $urandom_range(31, 0);
        next_rd_rank[1] = $urandom_range(31, 0);

        this.cand_req = next_cand_req;
        this.cand_box = next_cand_box;
        this.cand_score = next_cand_score;
        this.cand_cls = next_cand_cls;
        this.rd_rank = next_rd_rank;
    endfunction
endclass
