module top_k #(
    parameter RANK_COUNT=32
) (
    input clk,
    input rst,
    input sort_clr,
    input cand_req,
    input [41:0] cand_box,
    input [7:0] cand_score,
    input [6:0] cand_cls,
    input cand_end,
    input [4:0] rd_rank_a,
    input [4:0] rd_rank_b,
    input kill_we,
    input [4:0] kill_rank,

    output cand_ack,
    output reg list_ready,
    output reg [5:0] cand_cnt,
    output [1:0] rd_valid,
    output [41:0] box_a,
    output [41:0] box_b,
    output [20:0] area_a,
    output [20:0] area_b,
    output [6:0] cls_a,
    output [6:0] cls_b,
    output [7:0] score_a,
    output keep_a,
    output keep_b
);

    reg [RANK_COUNT-1:0] ranked_valid;
    reg [4:0] ranked_slot [0:RANK_COUNT-1];
    reg [7:0] ranked_score [0:RANK_COUNT-1];
    reg [RANK_COUNT-1:0] ranked_keep;
    reg [RANK_COUNT-1:0] free_slots;
    reg [69:0] payload_0 [0:RANK_COUNT-1];
    reg [69:0] payload_1 [0:RANK_COUNT-1];

    reg [RANK_COUNT-1:0] insert_mask;
    reg [4:0] free_slot;
    wire [RANK_COUNT-1:0] insert_at;
    wire list_full;
    wire store_candidate;
    wire [4:0] write_slot;

    wire [10:0] x_min;
    wire [9:0] y_min;
    wire [10:0] x_max;
    wire [9:0] y_max;
    wire [10:0] width;
    wire [9:0] height;
    wire [20:0] area;
    wire [69:0] write_payload;

    wire read_a_in_range;
    wire read_b_in_range;
    wire [4:0] read_rank_a;
    wire [4:0] read_rank_b;

    assign cand_ack = cand_req && !rst && !sort_clr && !list_ready;
    assign list_full = cand_cnt == RANK_COUNT;
    assign store_candidate = cand_ack && insert_mask[RANK_COUNT-1];
    assign insert_at = insert_mask & ~(insert_mask << 1);
    assign write_slot = list_full ? ranked_slot[RANK_COUNT-1] : free_slot;

    assign x_min = cand_box[41:31];
    assign y_min = cand_box[30:21];
    assign x_max = cand_box[20:10];
    assign y_max = cand_box[9:0];
    assign width = x_max - x_min;
    assign height = y_max - y_min;
    assign area = width * height;
    assign write_payload = {cand_box, cand_cls, area};

    assign read_a_in_range = {1'b0, rd_rank_a} < RANK_COUNT;
    assign read_b_in_range = {1'b0, rd_rank_b} < RANK_COUNT;
    assign read_rank_a = read_a_in_range ? rd_rank_a : 5'd0;
    assign read_rank_b = read_b_in_range ? rd_rank_b : 5'd0;
    assign rd_valid[0] = !rst && read_a_in_range && ranked_valid[read_rank_a];
    assign rd_valid[1] = !rst && read_b_in_range && ranked_valid[read_rank_b];
    assign score_a = rd_valid[0] ? ranked_score[read_rank_a] : 8'd0;
    assign keep_a = rd_valid[0] && ranked_keep[read_rank_a];
    assign keep_b = rd_valid[1] && ranked_keep[read_rank_b];
    assign {box_a, cls_a, area_a} = rd_valid[0] ? payload_0[ranked_slot[read_rank_a]] : 70'd0;
    assign {box_b, cls_b, area_b} = rd_valid[1] ? payload_1[ranked_slot[read_rank_b]] : 70'd0;

    always @* begin
        for (int p = 0; p < RANK_COUNT; p++) begin
            insert_mask[p] = !ranked_valid[p] || (cand_score > ranked_score[p]);
        end
    end

    always @* begin
        free_slot = 0;
        for (int p = RANK_COUNT - 1; p >= 0; p--) begin
            if (free_slots[p]) begin
                free_slot = p[4:0];
            end
        end
    end

    always @(posedge clk) begin
        if (store_candidate) begin
            payload_0[write_slot] <= write_payload;
            payload_1[write_slot] <= write_payload;
        end
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            cand_cnt <= 0;
            list_ready <= 0;
            ranked_valid <= 0;
            ranked_keep <= 0;
            free_slots <= {RANK_COUNT{1'b1}};
        end
        else if (sort_clr) begin
            cand_cnt <= 0;
            list_ready <= 0;
            ranked_valid <= 0;
            ranked_keep <= 0;
            free_slots <= {RANK_COUNT{1'b1}};
        end
        else if (!list_ready) begin
            if (store_candidate) begin
                if (insert_at[0]) begin
                    ranked_valid[0] <= 1'b1;
                    ranked_slot[0] <= write_slot;
                    ranked_score[0] <= cand_score;
                    ranked_keep[0] <= 1'b1;
                end
                for (int p = 1; p < RANK_COUNT; p++) begin
                    if (insert_at[p]) begin
                        ranked_valid[p] <= 1'b1;
                        ranked_slot[p] <= write_slot;
                        ranked_score[p] <= cand_score;
                        ranked_keep[p] <= 1'b1;
                    end
                    else if (insert_mask[p-1] && ranked_valid[p-1]) begin
                        ranked_valid[p] <= ranked_valid[p-1];
                        ranked_slot[p] <= ranked_slot[p-1];
                        ranked_score[p] <= ranked_score[p-1];
                        ranked_keep[p] <= ranked_keep[p-1];
                    end
                end
                if (!list_full) begin
                    cand_cnt <= cand_cnt + 6'd1;
                    free_slots[free_slot] <= 1'b0;
                end
            end
            if (cand_end) begin
                list_ready <= 1'b1;
            end
        end
        else if (kill_we && ({1'b0, kill_rank} < RANK_COUNT)) begin
            if (ranked_valid[kill_rank]) begin
                ranked_keep[kill_rank] <= 1'b0;
            end
        end
    end

endmodule