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
    logic dut_sort_clr = 1'b0;
    logic dut_cand_req = 1'b0;
    logic [41:0] dut_cand_box = '0;
    logic [7:0] dut_cand_score = '0;
    logic [6:0] dut_cand_cls = '0;
    logic dut_cand_end = 1'b0;
    wire dut_cand_ack;
    wire dut_list_ready;
    wire [5:0] dut_cand_cnt;

    logic [1:0] [4:0] dut_rd_rank = '0;
    logic dut_kill_we = 1'b0;
    logic [4:0] dut_kill_rank = '0;
    wire [1:0] dut_rd_valid;
    wire [1:0] [41:0] dut_rd_box;
    wire [7:0] dut_score_a;
    wire [1:0] [6:0] dut_rd_cls;
    wire [1:0] [20:0] dut_rd_area;
    wire [1:0] dut_keep;

    logic [41:0] reference_box [0:ENTRY_COUNT-1];
    logic [7:0] reference_score [0:ENTRY_COUNT-1];
    logic [6:0] reference_cls [0:ENTRY_COUNT-1];
    logic [20:0] reference_area [0:ENTRY_COUNT-1];
    logic reference_keep [0:ENTRY_COUNT-1];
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

    function bit expected_ack(input bit rst, input bit sort_clr, input bit cand_req);
        expected_ack = cand_req && !rst && !sort_clr && !reference_ready;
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
        input bit sort_clr,
        input bit cand_req,
        input bit [41:0] cand_box,
        input bit [7:0] cand_score,
        input bit [6:0] cand_cls,
        input bit cand_end,
        input bit kill_we,
        input bit [4:0] kill_rank
    );
        int row;
        int x_min;
        int y_min;
        int x_max;
        int y_max;

        if (rst || sort_clr) begin
            clear_reference();
        end
        else if (reference_ready) begin
            if (kill_we && kill_rank < reference_count) begin
                reference_keep[reference_row_at_rank[kill_rank]] = 1'b0;
            end
        end
        else begin
            if (expected_ack(rst, sort_clr, cand_req)) begin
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
                    reference_keep[row] = 1'b1;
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

    // Both lanes return {valid, keep, box, cls, area}
    function void check_lane(
        input string phase,
        input longint unsigned row,
        input string sample,
        input int lane,
        input logic [4:0] rank,
        input logic [71:0] actual_record
    );
        logic [71:0] expected_record;
        int record_row;

        expected_record = '0;
        if (rank < reference_count) begin
            record_row = reference_row_at_rank[rank];
            expected_record = {1'b1, reference_keep[record_row], reference_box[record_row],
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
        logic [4:0] rank_a;
        logic [7:0] expected_score;

        rank_a = dut_rd_rank[0];
        check_lane(phase, row, sample, 0, rank_a,
                   {dut_rd_valid[0], dut_keep[0], dut_rd_box[0], dut_rd_cls[0], dut_rd_area[0]});
        check_lane(phase, row, sample, 1, dut_rd_rank[1],
                   {dut_rd_valid[1], dut_keep[1], dut_rd_box[1], dut_rd_cls[1], dut_rd_area[1]});

        expected_score = '0;
        if (rank_a < reference_count) begin
            expected_score = reference_score[reference_row_at_rank[rank_a]];
        end
        assert(dut_score_a === expected_score)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s lane=0 rank=%0d: expected score=%h, got %h",
                   phase, row, cycle_count, sample, rank_a, expected_score, dut_score_a);
        end
    endfunction

    function void check_outputs(input string phase, input longint unsigned row, input string sample);
        bit ack;

        ack = expected_ack(dut_rst, dut_sort_clr, dut_cand_req);
        assert(dut_cand_ack === ack)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s: expected cand_ack=%b, got %b",
                   phase, row, cycle_count, sample, ack, dut_cand_ack);
        end
        assert(dut_cand_cnt === reference_count[5:0])
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s: expected cand_cnt=%0d, got %0d",
                   phase, row, cycle_count, sample, reference_count, dut_cand_cnt);
        end
        assert(dut_list_ready === reference_ready)
        else begin
            error_count = error_count + 1;
            $error("%s row=%0d cycle=%0d %s: expected list_ready=%b, got %b",
                   phase, row, cycle_count, sample, reference_ready, dut_list_ready);
        end

        check_reads(phase, row, sample);
    endfunction

    task automatic apply_driver_inputs();
        dut_rst = top_k_drv.rst;
        dut_sort_clr = top_k_drv.sort_clr;
        dut_cand_req = top_k_drv.cand_req;
        dut_cand_box = top_k_drv.cand_box;
        dut_cand_score = top_k_drv.cand_score;
        dut_cand_cls = top_k_drv.cand_cls;
        dut_cand_end = top_k_drv.cand_end;
        dut_rd_rank[0] = top_k_drv.rd_rank_a;
        dut_rd_rank[1] = top_k_drv.rd_rank_b;
        dut_kill_we = top_k_drv.kill_we;
        dut_kill_rank = top_k_drv.kill_rank;
    endtask

    task automatic check_cycle(input string phase, input longint unsigned row);
        cycle_count = cycle_count + 1;
        #0.1;
        check_outputs(phase, row, "before edge");
        @(posedge clk);
        update_reference(dut_rst, dut_sort_clr, dut_cand_req, dut_cand_box, dut_cand_score,
                         dut_cand_cls, dut_cand_end, dut_kill_we, dut_kill_rank);
        #0.1;
        check_outputs(phase, row, "after edge");
    endtask

    task automatic sweep_reads(input string phase, input longint unsigned row);
        for (int rank = 0; rank < ENTRY_COUNT; rank++) begin
            top_k_drv.drive_rank_sweep(rank, ENTRY_COUNT);
            apply_driver_inputs();
            #0.1;
            check_reads(phase, row, "rank sweep");
        end
    endtask

    // Scenario
    initial begin
        int seed;

        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end

        top_k_drv = new();
        seed = RANDOM_SEED;
        seed = $urandom(seed);
        $display("Top-K random seed %0d, iterations %0d", RANDOM_SEED, ITERATION_COUNT);

        top_k_drv.start_random(ENTRY_COUNT);

        // Assert asynchronous reset before the first rising edge
        #1;
        top_k_drv.drive_reset(1'b1);
        apply_driver_inputs();
        clear_reference();
        #0.1;
        check_outputs("startup", 0, "reset asserted");
        #0.9;
        top_k_drv.drive_reset(1'b0);
        apply_driver_inputs();

        // Fill the list with ties, then present scores 101, 99, 101 and 100 at capacity
        for (int candidate = 0; candidate < ENTRY_COUNT + 4; candidate++) begin
            @(negedge clk);
            top_k_drv.drive_cutoff_candidate(candidate, ENTRY_COUNT);
            apply_driver_inputs();
            check_cycle("directed fill and cutoff", candidate);
            sweep_reads("directed fill and cutoff", candidate);
        end

        // End the tensor before suppression begins
        @(negedge clk);
        top_k_drv.drive_end();
        apply_driver_inputs();
        check_cycle("directed end", 0);

        // Read the killed rank on both ports, then sweep the complete list
        @(negedge clk);
        top_k_drv.drive_kill(5'd7);
        apply_driver_inputs();
        check_cycle("directed kill", 0);
        sweep_reads("directed kill", 0);

        // Clear synchronously and begin a new tensor
        @(negedge clk);
        top_k_drv.drive_clear();
        apply_driver_inputs();
        check_cycle("directed clear", 0);
        sweep_reads("directed clear", 0);

        @(negedge clk);
        top_k_drv.drive_next_tensor();
        apply_driver_inputs();
        check_cycle("directed next tensor", 0);

        // Reset the populated list between rising edges with cand_req held high
        #0.9;
        top_k_drv.drive_reset(1'b1);
        apply_driver_inputs();
        clear_reference();
        #0.1;
        check_outputs("directed reset", 0, "reset asserted");
        #0.9;
        top_k_drv.drive_reset(1'b0);
        apply_driver_inputs();
        #0.1;
        check_outputs("directed reset", 0, "reset released");

        for (longint unsigned iteration = 1; iteration <= ITERATION_COUNT; iteration++) begin
            @(negedge clk);
            top_k_drv.drive_values(iteration, ITERATION_COUNT, reference_ready, next_ordinal);
            apply_driver_inputs();
            check_cycle("random", iteration);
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
        .sort_clr(dut_sort_clr),
        .cand_req(dut_cand_req),
        .cand_box(dut_cand_box),
        .cand_score(dut_cand_score),
        .cand_cls(dut_cand_cls),
        .cand_end(dut_cand_end),
        .rd_rank_a(dut_rd_rank[0]),
        .rd_rank_b(dut_rd_rank[1]),
        .kill_we(dut_kill_we),
        .kill_rank(dut_kill_rank),

        .cand_ack(dut_cand_ack),
        .list_ready(dut_list_ready),
        .cand_cnt(dut_cand_cnt),
        .rd_valid(dut_rd_valid),
        .box_a(dut_rd_box[0]),
        .box_b(dut_rd_box[1]),
        .area_a(dut_rd_area[0]),
        .area_b(dut_rd_area[1]),
        .cls_a(dut_rd_cls[0]),
        .cls_b(dut_rd_cls[1]),
        .score_a(dut_score_a),
        .keep_a(dut_keep[0]),
        .keep_b(dut_keep[1])
    );
endmodule
`default_nettype wire
