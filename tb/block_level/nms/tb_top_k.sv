`timescale 1ns / 1ps
`default_nettype none

module tb_top_k #(
    parameter integer ITERATION_COUNT = 100,
    parameter integer RANDOM_SEED = 1
);
    // need to `include AFTER parameter declarations
    `include "top_k_driver.sv"

    localparam time TIMEOUT = 300000;
    localparam CLK_PERIOD = 10;
    localparam MAX_ERRORS = 10;
    localparam ENTRY_COUNT = 32;

    int error_count = 0;
    longint unsigned cycle_count = 0;

    logic clk = 1'b0;
    logic dut_rst = 1'b0;
    logic dut_list_clear = 1'b0;
    logic dut_cand_req = 1'b0;
    logic [41:0] dut_cand_box = '0;
    logic [7:0] dut_cand_score = '0;
    logic [6:0] dut_cand_cls = '0;
    logic dut_cand_end = 1'b0;
    wire dut_cand_ack;
    wire dut_list_ready;
    wire [5:0] dut_list_count;

    logic [1:0] [4:0] dut_rd_rank = '0;
    wire [1:0] dut_rd_valid;
    wire [1:0] [41:0] dut_rd_box;
    wire [1:0] [7:0] dut_rd_score;
    wire [1:0] [6:0] dut_rd_cls;
    wire [1:0] [20:0] dut_rd_area;

    logic [41:0] reference_box [0:ENTRY_COUNT-1];
    logic [7:0] reference_score [0:ENTRY_COUNT-1];
    logic [6:0] reference_cls [0:ENTRY_COUNT-1];
    logic [20:0] reference_area [0:ENTRY_COUNT-1];
    longint unsigned reference_ordinal [0:ENTRY_COUNT-1];
    int reference_row_at_rank [0:ENTRY_COUNT-1];
    longint unsigned next_ordinal;
    int reference_count;
    bit reference_ready;

    top_k_driver top_k_drv;

// File dump settings
`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_top_k.vcd");
        $dumpvars(0, tb_top_k);
    end
`endif // WAVE_DUMP

    // End after timeout if the scenario stops advancing
    initial begin
        longint unsigned previous_cycle;

        previous_cycle = cycle_count;
        forever begin
            #TIMEOUT;
            if (cycle_count == previous_cycle) begin
                $fatal(1, "Top-K test stalled at cycle %0d", cycle_count);
            end
            previous_cycle = cycle_count;
        end
    end

    // End if error count reached
    initial begin
        forever begin
            #1;
            if (error_count >= MAX_ERRORS) begin
                $fatal(1, "Max error count reached!");
            end
        end
    end

    // Clock logic
    always #(CLK_PERIOD / 2) begin
        clk = ~clk;
    end

    function void clear_reference();
        reference_count = 0;
        reference_ready = 1'b0;
        next_ordinal = 0;
    endfunction

    function bit expected_ack(input bit rst, input bit list_clear, input bit cand_req);
        expected_ack = cand_req && !rst && !list_clear && !reference_ready;
    endfunction

    // Count the records ahead of each unordered reference row
    function void rebuild_reference_ranks();
        int rank;

        for (int i = 0; i < reference_count; i++) begin
            rank = 0;
            for (int j = 0; j < reference_count; j++) begin
                if (reference_score[j] > reference_score[i] ||
                    (reference_score[j] == reference_score[i] &&
                     reference_ordinal[j] < reference_ordinal[i])) begin
                    rank = rank + 1;
                end
            end
            reference_row_at_rank[rank] = i;
        end
    endfunction

    function void update_reference(
        input bit rst,
        input bit list_clear,
        input bit cand_req,
        input bit [41:0] cand_box,
        input bit [7:0] cand_score,
        input bit [6:0] cand_cls,
        input bit cand_end
    );
        int row;
        int x_min;
        int y_min;
        int x_max;
        int y_max;

        if (rst || list_clear) begin
            clear_reference();
        end
        else if (!reference_ready) begin
            if (expected_ack(rst, list_clear, cand_req)) begin
                if (reference_count < ENTRY_COUNT) begin
                    row = reference_count;
                    reference_count = reference_count + 1;
                end
                else begin
                    // At capacity, find the lowest score and newest tie
                    row = 0;
                    for (int i = 1; i < ENTRY_COUNT; i++) begin
                        if (reference_score[i] < reference_score[row] ||
                            (reference_score[i] == reference_score[row] &&
                             reference_ordinal[i] > reference_ordinal[row])) begin
                            row = i;
                        end
                    end
                    if (cand_score <= reference_score[row]) begin
                        row = -1;
                    end
                end

                if (row >= 0) begin
                    x_min = cand_box[41:31];
                    y_min = cand_box[30:21];
                    x_max = cand_box[20:10];
                    y_max = cand_box[9:0];

                    reference_box[row] = cand_box;
                    reference_score[row] = cand_score;
                    reference_cls[row] = cand_cls;
                    reference_area[row] = (x_max - x_min) * (y_max - y_min);
                    reference_ordinal[row] = next_ordinal;
                    rebuild_reference_ranks();
                end
                next_ordinal = next_ordinal + 1;
            end
            if (cand_end) begin
                reference_ready = 1'b1;
            end
        end
    endfunction

    // A lane returns {valid, box, score, cls, area}
    function void check_lane(
        input string phase,
        input longint unsigned row,
        input string sample,
        input int lane,
        input logic [4:0] rank,
        input logic [78:0] actual_record
    );
        logic [78:0] expected_record;
        int record_row;

        expected_record = '0;
        if (rank < reference_count) begin
            record_row = reference_row_at_rank[rank];
            expected_record = {1'b1, reference_box[record_row], reference_score[record_row],
                               reference_cls[record_row], reference_area[record_row]};
        end

        assert(actual_record === expected_record)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s lane=%0d rank=%0d: expected record=%h, got %h",
                   phase, row, cycle_count, sample, lane, rank, expected_record, actual_record);
        end
    endfunction

    function void check_reads(input string phase, input longint unsigned row, input string sample);
        check_lane(phase, row, sample, 0, dut_rd_rank[0],
                   {dut_rd_valid[0], dut_rd_box[0], dut_rd_score[0], dut_rd_cls[0], dut_rd_area[0]});
        check_lane(phase, row, sample, 1, dut_rd_rank[1],
                   {dut_rd_valid[1], dut_rd_box[1], dut_rd_score[1], dut_rd_cls[1], dut_rd_area[1]});
    endfunction

    function void check_outputs(input string phase, input longint unsigned row, input string sample);
        bit ack;

        ack = expected_ack(dut_rst, dut_list_clear, dut_cand_req);
        assert(dut_cand_ack === ack)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s: expected cand_ack=%b, got %b",
                   phase, row, cycle_count, sample, ack, dut_cand_ack);
        end
        assert(dut_list_count === reference_count[5:0])
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s: expected list_count=%0d, got %0d",
                   phase, row, cycle_count, sample, reference_count, dut_list_count);
        end
        assert(dut_list_ready === reference_ready)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s: expected list_ready=%b, got %b",
                   phase, row, cycle_count, sample, reference_ready, dut_list_ready);
        end

        check_reads(phase, row, sample);
    endfunction

    function int parse_decimal(
        input string token,
        input int limit,
        input string field,
        input string path,
        input longint unsigned row
    );
        int value;
        bit [7:0] digit;

        value = 0;
        for (int i = 0; i < token.len(); i++) begin
            digit = token[i];
            if (digit < "0" || digit > "9") begin
                $fatal(1, "%s row %0d: %s must contain decimal digits, got '%s'", path, row, field, token);
            end
            value = value * 10 + (digit - "0");
            if (value > limit) begin
                $fatal(1, "%s row %0d: %s must be in 0..%0d, got '%s'", path, row, field, limit, token);
            end
        end
        parse_decimal = value;
    endfunction

    // Scenario
    initial begin
        int seed;
        int unsigned early_close_target;
        longint unsigned clear_iteration;
        string vector_path;

        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end

        top_k_drv = new();
        seed = RANDOM_SEED;
        seed = $urandom(seed);
        $display("Top-K random seed %0d, iterations %0d", RANDOM_SEED, ITERATION_COUNT);

        early_close_target = ENTRY_COUNT + $urandom_range(8, 4);
        clear_iteration = 0;

        // Assert asynchronous reset before the first rising edge
        #1;
        dut_rst = 1'b1;
        clear_reference();
        #0.1;
        check_outputs("startup", 0, "reset asserted");
        #0.9;
        dut_rst = 1'b0;

        for (longint unsigned iteration = 1; iteration <= ITERATION_COUNT; iteration++) begin
            @(negedge clk);
            cycle_count = cycle_count + 1;
            top_k_drv.drive_values();

            dut_list_clear = iteration == clear_iteration;
            dut_cand_req = top_k_drv.cand_req && !reference_ready && !dut_list_clear;
            dut_cand_box = top_k_drv.cand_box;
            dut_cand_score = top_k_drv.cand_score;
            dut_cand_cls = top_k_drv.cand_cls;
            dut_cand_end = iteration == ITERATION_COUNT;
            dut_rd_rank = top_k_drv.rd_rank;

            // Leave room for a frozen sample, a clear, and another collecting cycle
            if (clear_iteration == 0 && next_ordinal >= early_close_target &&
                iteration + 3 <= ITERATION_COUNT) begin
                dut_cand_end = 1'b1;
                clear_iteration = iteration + 2;
            end

            #0.1;
            check_outputs("random", iteration, "before edge");
            @(posedge clk);
            update_reference(dut_rst, dut_list_clear, dut_cand_req, dut_cand_box,
                             dut_cand_score, dut_cand_cls, dut_cand_end);
            #0.1;
            check_outputs("random", iteration, "after edge");
        end

        if ($value$plusargs("TOP_K_VECTORS=%s", vector_path)) begin
            int vector_file;
            int chars_read;
            longint unsigned replay_row;
            bit replay_eof;
            int unsigned max_rank;
            string vector_line;
            string x_min_token;
            string y_min_token;
            string x_max_token;
            string y_max_token;
            string score_token;
            string cls_token;
            string extra_token;
            bit [10:0] x_min;
            bit [9:0] y_min;
            bit [10:0] x_max;
            bit [9:0] y_max;

            vector_file = $fopen(vector_path, "r");
            if (vector_file == 0) begin
                $fatal(1, "Could not open Top-K vectors '%s'", vector_path);
            end

            replay_row = 0;
            replay_eof = 1'b0;
            while (!replay_eof) begin
                @(negedge clk);
                cycle_count = cycle_count + 1;

                // Cycle zero clears the previous tensor before reading any rows
                dut_list_clear = replay_row == 0;
                dut_cand_req = 1'b0;
                dut_cand_box = '0;
                dut_cand_score = '0;
                dut_cand_cls = '0;
                max_rank = ENTRY_COUNT - 1;

                if (!dut_list_clear) begin
                    chars_read = $fgets(vector_line, vector_file);
                    if (chars_read == 0) begin
                        if (!$feof(vector_file)) begin
                            $fatal(1, "%s row %0d: could not read candidate", vector_path, replay_row);
                        end
                        $fclose(vector_file);
                        replay_eof = 1'b1;
                        if (reference_count > 0) begin
                            max_rank = reference_count - 1;
                        end
                    end
                    else begin
                        if ($sscanf(vector_line, "%s %s %s %s %s %s %s",
                                    x_min_token, y_min_token, x_max_token, y_max_token,
                                    score_token, cls_token, extra_token) != 6) begin
                            $fatal(1, "%s row %0d: expected x_min y_min x_max y_max score cls",
                                   vector_path, replay_row);
                        end

                        x_min = parse_decimal(x_min_token, 2047, "x_min", vector_path, replay_row);
                        y_min = parse_decimal(y_min_token, 1023, "y_min", vector_path, replay_row);
                        x_max = parse_decimal(x_max_token, 2047, "x_max", vector_path, replay_row);
                        y_max = parse_decimal(y_max_token, 1023, "y_max", vector_path, replay_row);
                        dut_cand_score = parse_decimal(score_token, 255, "score", vector_path, replay_row);
                        dut_cand_cls = parse_decimal(cls_token, 127, "cls", vector_path, replay_row);
                        if (x_min > x_max || y_min > y_max) begin
                            $fatal(1, "%s row %0d: box corners must be ordered", vector_path, replay_row);
                        end
                        dut_cand_box = {x_min, y_min, x_max, y_max};
                        dut_cand_req = 1'b1;
                    end
                end

                dut_cand_end = replay_eof;
                dut_rd_rank[0] = $urandom_range(max_rank, 0);
                dut_rd_rank[1] = $urandom_range(max_rank, 0);

                #0.1;
                check_outputs(vector_path, replay_row, "before edge");
                @(posedge clk);
                update_reference(dut_rst, dut_list_clear, dut_cand_req, dut_cand_box,
                                 dut_cand_score, dut_cand_cls, dut_cand_end);
                #0.1;
                check_outputs(vector_path, replay_row, "after edge");
                replay_row = replay_row + 1;
            end
            // Exclude the clear and end-only cycles from the row count
            $display("Top-K replayed %0d rows from %s", replay_row - 2, vector_path);
        end

        assert(error_count === 0)
        else begin
            $fatal(1, "Top-K test expected 0 errors, got %0d", error_count);
        end
        $finish(2);
    end

    // DUT instantiation
    top_k dut (
        .clk(clk),
        .rst(dut_rst),
        .list_clear(dut_list_clear),
        .cand_req(dut_cand_req),
        .cand_box(dut_cand_box),
        .cand_score(dut_cand_score),
        .cand_cls(dut_cand_cls),
        .cand_end(dut_cand_end),
        .rd_rank(dut_rd_rank),

        .cand_ack(dut_cand_ack),
        .list_ready(dut_list_ready),
        .list_count(dut_list_count),
        .rd_valid(dut_rd_valid),
        .rd_box(dut_rd_box),
        .rd_score(dut_rd_score),
        .rd_cls(dut_rd_cls),
        .rd_area(dut_rd_area)
    );
endmodule
`default_nettype wire
