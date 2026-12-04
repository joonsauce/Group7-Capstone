module top_k #(
    parameter RANK_COUNT=32
) (
    input clk,
    input rst,
    input list_clear,
    input cand_req,
    input [41:0] cand_box,
    input [7:0] cand_score,
    input [6:0] cand_cls,
    input cand_end,
    input [1:0] [4:0] rd_rank,

    output cand_ack,
    output reg list_ready,
    output reg [5:0] list_count,
    output [1:0] rd_valid,
    output [1:0] [41:0] rd_box,
    output [1:0] [7:0] rd_score,
    output [1:0] [6:0] rd_cls,
    output [1:0] [20:0] rd_area
);

    reg [7:0] ranked_score [0:RANK_COUNT-1];
    reg [4:0] ranked_slot [0:RANK_COUNT-1];
    reg [RANK_COUNT-1:0] free_slots;
    reg [69:0] payload_0 [0:RANK_COUNT-1];
    reg [69:0] payload_1 [0:RANK_COUNT-1];

    reg [RANK_COUNT-1:0] insert_mask;
    reg [4:0] free_slot;
    wire [RANK_COUNT-1:0] insert_at;
    wire [1:0] [4:0] read_rank;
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

    assign cand_ack = cand_req && !rst && !list_clear && !list_ready;
    assign list_full = list_count == RANK_COUNT;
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

    assign rd_valid[0] = !rst && ({1'b0, rd_rank[0]} < list_count) && ({1'b0, rd_rank[0]} < RANK_COUNT);
    assign rd_valid[1] = !rst && ({1'b0, rd_rank[1]} < list_count) && ({1'b0, rd_rank[1]} < RANK_COUNT);
    assign read_rank[0] = ({1'b0, rd_rank[0]} < RANK_COUNT) ? rd_rank[0] : 5'd0;
    assign read_rank[1] = ({1'b0, rd_rank[1]} < RANK_COUNT) ? rd_rank[1] : 5'd0;
    assign rd_score[0] = rd_valid[0] ? ranked_score[read_rank[0]] : 8'd0;
    assign rd_score[1] = rd_valid[1] ? ranked_score[read_rank[1]] : 8'd0;
    assign {rd_box[0], rd_cls[0], rd_area[0]} = rd_valid[0] ? payload_0[ranked_slot[read_rank[0]]] : 70'd0;
    assign {rd_box[1], rd_cls[1], rd_area[1]} = rd_valid[1] ? payload_1[ranked_slot[read_rank[1]]] : 70'd0;

    always @* begin
        for (int p = 0; p < RANK_COUNT; p++) begin
            insert_mask[p] = (p[5:0] >= list_count) || (cand_score > ranked_score[p]);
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
            list_count <= 0;
            list_ready <= 0;
            free_slots <= {RANK_COUNT{1'b1}};
        end
        else if (list_clear) begin
            list_count <= 0;
            list_ready <= 0;
            free_slots <= {RANK_COUNT{1'b1}};
        end
        else if (!list_ready) begin
            if (store_candidate) begin
                if (insert_at[0]) begin
                    ranked_score[0] <= cand_score;
                    ranked_slot[0] <= write_slot;
                end
                for (int p = 1; p < RANK_COUNT; p++) begin
                    if (insert_at[p]) begin
                        ranked_score[p] <= cand_score;
                        ranked_slot[p] <= write_slot;
                    end
                    else if (insert_mask[p-1] && (p[5:0] <= list_count)) begin
                        ranked_score[p] <= ranked_score[p-1];
                        ranked_slot[p] <= ranked_slot[p-1];
                    end
                end
                if (!list_full) begin
                    list_count <= list_count + 6'd1;
                    free_slots[free_slot] <= 1'b0;
                end
            end
            if (cand_end) begin
                list_ready <= 1'b1;
            end
        end
    end

endmodule