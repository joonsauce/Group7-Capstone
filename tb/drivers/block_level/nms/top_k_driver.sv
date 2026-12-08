class top_k_driver;
    bit rst;
    bit sort_clr;
    bit cand_req;
    bit [41:0] cand_box;
    bit [7:0] cand_score;
    bit [6:0] cand_cls;
    bit cand_end;
    bit [4:0] rd_rank_a;
    bit [4:0] rd_rank_b;
    bit kill_we;
    bit [4:0] kill_rank;

    int unsigned early_close_target;
    longint unsigned clear_iteration;

    function void start_random(input int entry_count);
        this.early_close_target = entry_count + $urandom_range(8, 4);
        this.clear_iteration = 0;
    endfunction

    function void drive_values(
        input longint unsigned iteration,
        input int iteration_count,
        input bit list_ready,
        input longint unsigned accepted_count
    );
        bit next_cand_req;
        bit [41:0] next_cand_box;
        bit [7:0] next_cand_score;
        bit [6:0] next_cand_cls;
        bit [4:0] next_rd_rank_a;
        bit [4:0] next_rd_rank_b;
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
        next_rd_rank_a = $urandom_range(31, 0);
        next_rd_rank_b = $urandom_range(31, 0);

        this.sort_clr = iteration == this.clear_iteration;
        this.cand_req = next_cand_req && !list_ready && !this.sort_clr;
        this.cand_box = next_cand_box;
        this.cand_score = next_cand_score;
        this.cand_cls = next_cand_cls;
        this.cand_end = iteration == iteration_count;
        this.rd_rank_a = next_rd_rank_a;
        this.rd_rank_b = next_rd_rank_b;
        this.kill_we = 1'b0;

        // Leave room to read the frozen list, clear it, and collect again.
        if (this.clear_iteration == 0 && accepted_count >= this.early_close_target &&
            iteration + 3 <= iteration_count) begin
            this.cand_end = 1'b1;
            this.clear_iteration = iteration + 2;
        end
    endfunction

    function void drive_reset(input bit active);
        this.rst = active;
    endfunction

    function void drive_candidate(
        input bit [41:0] box,
        input bit [7:0] score,
        input bit [6:0] cls
    );
        this.sort_clr = 1'b0;
        this.cand_req = 1'b1;
        this.cand_box = box;
        this.cand_score = score;
        this.cand_cls = cls;
        this.cand_end = 1'b0;
        this.kill_we = 1'b0;
    endfunction

    function void drive_cutoff_candidate(input int candidate, input int entry_count);
        bit [41:0] next_box;
        bit [7:0] next_score;

        // Candidate 0 spans the full range and candidate 1 has zero width.
        if (candidate == 0) begin
            next_box = {11'd0, 10'd0, 11'd2047, 10'd1023};
        end
        else begin
            next_box = {11'd5, 10'd17, 11'd4 + candidate[10:0], 10'd36};
        end

        case (candidate)
            entry_count, entry_count + 2: begin
                next_score = 8'd101;
            end
            entry_count + 1: begin
                next_score = 8'd99;
            end
            default: begin
                next_score = 8'd100;
            end
        endcase

        drive_candidate(next_box, next_score, candidate[6:0]);
    endfunction

    function void drive_end();
        this.cand_req = 1'b0;
        this.cand_end = 1'b1;
    endfunction

    function void drive_kill(input bit [4:0] rank);
        this.cand_end = 1'b0;
        this.kill_we = 1'b1;
        this.kill_rank = rank;
        this.rd_rank_a = rank;
        this.rd_rank_b = rank;
    endfunction

    function void drive_clear();
        this.sort_clr = 1'b1;
        this.kill_we = 1'b0;
        this.rd_rank_a = this.kill_rank;
        this.rd_rank_b = 5'd0;
    endfunction

    function void drive_next_tensor();
        drive_candidate({11'd5, 10'd17, 11'd36, 10'd36}, 8'd255, 7'd127);
        this.rd_rank_a = 5'd0;
        this.rd_rank_b = 5'd0;
    endfunction

    function void drive_rank_sweep(input int rank, input int entry_count);
        this.rd_rank_a = rank[4:0];
        this.rd_rank_b = entry_count - 1 - rank;
    endfunction
endclass
