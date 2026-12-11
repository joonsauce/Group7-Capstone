module suppression_engine (
    input clk_sys,
    input rst,
    input cand_end,
    input [7:0] iou_thr,
    input [5:0] cand_cnt,
    output [4:0] rd_rank_a,
    output [4:0] rd_rank_b,
    input [6:0] cls_a,
    input [6:0] cls_b,
    input keep_b,
    output pair_vld,
    output reg [7:0] iou_thr_s,
    input ovl_vld,
    input overlap,
    output kill_we,
    output [4:0] kill_rank,
    output reg sup_done
);

    localparam [1:0] IDLE = 2'd0;
    localparam [1:0] SCAN = 2'd1;
    localparam [1:0] DRAIN = 2'd2;

    reg [1:0] state;
    reg cand_end_prev;
    reg [5:0] cand_cnt_s;
    reg [4:0] rank_i;
    reg [4:0] rank_j;
    reg [2:0] pending;
    reg row_hit;

    wire scanning;
    wire [5:0] rank_i_next;
    wire [4:0] rank_j_next;
    wire last_slot;
    wire result_vld;
    wire [2:0] pending_next;
    wire row_hit_next;
    wire row_done;

    assign scanning = (state == SCAN);
    assign rank_i_next = {1'b0, rank_i} + 6'd1;
    assign rank_j_next = rank_j + 5'd1;
    assign last_slot = (rank_j_next == rank_i);

    assign rd_rank_a = rank_i;
    assign rd_rank_b = rank_j;
    assign pair_vld = ~rst & scanning & keep_b & (cls_a == cls_b);

    // Resolve the row using the issue and return sampled on this edge.
    assign result_vld = ovl_vld & ((pending != 3'd0) | pair_vld);
    assign pending_next = (pair_vld == result_vld) ? pending :
        (pair_vld ? (pending + 3'd1) : (pending - 3'd1));
    assign row_hit_next = row_hit | (result_vld & overlap);
    assign row_done = ((scanning & last_slot) | (state == DRAIN)) & (pending_next == 3'd0);
    assign kill_we = ~rst & row_done & row_hit_next;
    assign kill_rank = rank_i;

    always @(posedge clk_sys or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            cand_end_prev <= 1'b0;
            cand_cnt_s <= 6'd0;
            rank_i <= 5'd0;
            rank_j <= 5'd0;
            pending <= 3'd0;
            row_hit <= 1'b0;
            iou_thr_s <= 8'd0;
            sup_done <= 1'b0;
        end
        else begin
            cand_end_prev <= cand_end;
            sup_done <= 1'b0;

            if (state == IDLE) begin
                if (cand_end & ~cand_end_prev) begin
                    cand_cnt_s <= cand_cnt;
                    iou_thr_s <= iou_thr;

                    if (cand_cnt[5:1] == 5'd0) begin
                        sup_done <= 1'b1;
                    end
                    else begin
                        state <= SCAN;
                        rank_i <= 5'd1;
                    end
                end
            end
            else if (row_done) begin
                rank_j <= 5'd0;
                pending <= 3'd0;
                row_hit <= 1'b0;

                if (rank_i_next == cand_cnt_s) begin
                    state <= IDLE;
                    rank_i <= 5'd0;
                    sup_done <= 1'b1;
                end
                else begin
                    state <= SCAN;
                    rank_i <= rank_i_next[4:0];
                end
            end
            else begin
                pending <= pending_next;
                row_hit <= row_hit_next;

                if (scanning & last_slot) begin
                    state <= DRAIN;
                end
                else if (scanning) begin
                    rank_j <= rank_j_next;
                end
            end
        end
    end

endmodule