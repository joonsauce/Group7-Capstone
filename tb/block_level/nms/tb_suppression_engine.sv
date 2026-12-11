`timescale 1ns / 1ps
`default_nettype none
`include "suppression_engine_driver.sv"

module tb_suppression_engine #(
    parameter integer ITERATION_COUNT = 200,
    parameter integer RANDOM_SEED = 1
);
    localparam CLK_PERIOD = 10;
    localparam MAX_CANDIDATES = 32;
    localparam MAX_LATENCY = 4;
    localparam MAX_PAIRS = MAX_CANDIDATES * (MAX_CANDIDATES - 1) / 2;
    localparam MAX_CYCLES = MAX_PAIRS + (MAX_CANDIDATES - 1) * MAX_LATENCY;
    localparam time TIMEOUT = (64'd1 + ITERATION_COUNT) * (MAX_CYCLES + 10) * CLK_PERIOD;
    localparam MAX_ERRORS = 10;

    logic clk_sys = 1'b0;
    logic dut_rst = 1'b0;
    logic dut_cand_end = 1'b0;
    logic [7:0] dut_iou_thr = '0;
    logic [5:0] dut_cand_cnt = '0;
    wire [6:0] dut_cls_a, dut_cls_b;
    wire dut_keep_b, dut_ovl_vld, dut_overlap;
    wire [4:0] dut_rd_rank_a, dut_rd_rank_b;
    wire dut_pair_vld;
    wire [7:0] dut_iou_thr_s;
    wire dut_kill_we;
    wire [4:0] dut_kill_rank;
    wire dut_sup_done;

    suppression_engine_driver suppression_drv;
    logic [6:0] classes [0:MAX_CANDIDATES-1];
    logic [MAX_CANDIDATES-1:0] live_keep;
    logic load_candidates = 1'b0;
    logic [MAX_LATENCY-1:0] valid_pipeline, hit_pipeline;
    bit driven_overlap;
    int response_latency = 0;

    bit interrupt_tensor;
    int error_count = 0;
    int completions = 0;
    int interruptions = 0;
    int issued_pairs, max_issues_per_tensor = 0;
    bit [MAX_LATENCY:0] seen_reply_latencies;
    bit [2:0] seen_counts;
    bit [1:0] seen_overlaps, seen_decisions;

    logic active = 1'b0;
    logic previous_cand_end, expected_done_at_edge;
    logic [7:0] sampled_threshold;
    int sampled_count, sampled_latency;
    logic [MAX_CANDIDATES-1:0] expected_keep;
    logic [MAX_LATENCY-1:0] expected_valid_pipeline, expected_hit_pipeline;
    int expected_rank_a, slots_scanned, last_response_edge, elapsed_edges;
    logic row_hit;

`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_suppression_engine.vcd");
        $dumpvars(0, tb_suppression_engine);
    end
`endif

    initial begin
        #TIMEOUT;
        $fatal(1, "Suppression engine test timed out");
    end

    always #1 begin
        if (error_count >= MAX_ERRORS) begin
            $fatal(1, "Max error count reached!");
        end
    end

    always #(CLK_PERIOD / 2) begin
        clk_sys = ~clk_sys;
    end

    // Sorter reads and IoU replies follow the DUT's requests.
    assign dut_cls_a = classes[dut_rd_rank_a];
    assign dut_cls_b = classes[dut_rd_rank_b];
    assign dut_keep_b = live_keep[dut_rd_rank_b];
    assign dut_ovl_vld = !dut_rst &&
        ((response_latency == 0) ? dut_pair_vld : valid_pipeline[response_latency-1]);
    assign dut_overlap = dut_ovl_vld && response_latency != 0
        ? hit_pipeline[response_latency-1] : driven_overlap;

    always @(posedge clk_sys or posedge dut_rst) begin
        if (dut_rst) begin
            live_keep <= '0;
            valid_pipeline <= '0;
            hit_pipeline <= '0;
        end
        else begin
            valid_pipeline <= {valid_pipeline[MAX_LATENCY-2:0], dut_pair_vld};
            hit_pipeline <= {hit_pipeline[MAX_LATENCY-2:0], dut_pair_vld & driven_overlap};

            if (load_candidates) begin
                for (int rank = 0; rank < MAX_CANDIDATES; rank++) begin
                    live_keep[rank] <= rank < dut_cand_cnt;
                end
            end
            else if (dut_kill_we) begin
                live_keep[dut_kill_rank] <= 1'b0;
            end
        end
    end

    always @(posedge clk_sys or posedge dut_rst) begin
        if (dut_rst) begin
            if (active) begin
                chk_pending_iou_at_reset:
                assert (interrupt_tensor && issued_pairs == 1 && valid_pipeline === 4'b0001)
                else begin
                    error_count++;
                    $error("rst=%b interrupt/issued/valid: expected 1/1/0001, got %b/%0d/%b",
                           dut_rst, interrupt_tensor, issued_pairs, valid_pipeline);
                end
                interruptions++;
            end
            active = 1'b0;
            previous_cand_end = 1'b0;
            expected_done_at_edge = 1'b0;
            sampled_threshold = '0;
            expected_keep = '0;
            expected_valid_pipeline = '0;
            expected_hit_pipeline = '0;
            elapsed_edges = 0;

            #0.1;
            chk_reset_outputs:
            assert ({dut_rd_rank_a, dut_rd_rank_b, dut_pair_vld, dut_iou_thr_s,
                     dut_kill_we, dut_kill_rank, dut_sup_done, dut_ovl_vld} === '0)
            else begin
                error_count++;
                $error("rst=%b ranks/issue/threshold/kill/done/return: expected (0,0)/0/0/(0,0)/0/0, got (%0d,%0d)/%b/%0d/(%b,%0d)/%b/%b",
                       dut_rst, dut_rd_rank_a, dut_rd_rank_b, dut_pair_vld, dut_iou_thr_s,
                       dut_kill_we, dut_kill_rank, dut_sup_done, dut_ovl_vld);
            end
            chk_reset_model_state:
            assert ({live_keep, valid_pipeline, hit_pipeline} === '0)
            else begin
                error_count++;
                $error("rst=%b keep/valid/hit: expected 0/0/0, got %h/%b/%b",
                       dut_rst, live_keep, valid_pipeline, hit_pipeline);
            end
        end
        else begin
            logic accept_start, expected_done, row_finished;
            logic expected_issue, expected_return, expected_overlap, expected_kill;
            int expected_rank_b;

            accept_start = !active && dut_cand_end && !previous_cand_end;
            expected_done = 1'b0;
            expected_issue = 1'b0;
            if (active) begin
                elapsed_edges++;
                expected_rank_b = (slots_scanned < expected_rank_a) ? slots_scanned : expected_rank_a - 1;
                chk_read_ranks:
                assert ({dut_rd_rank_a, dut_rd_rank_b} === {expected_rank_a[4:0], expected_rank_b[4:0]})
                else begin
                    error_count++;
                    $error("delay=%0d edge=%0d ranks: expected %0d/%0d, got %0d/%0d",
                           sampled_latency, elapsed_edges, expected_rank_a, expected_rank_b,
                           dut_rd_rank_a, dut_rd_rank_b);
                end

                if (slots_scanned < expected_rank_a) begin
                    expected_issue = expected_keep[expected_rank_b] &&
                                     classes[expected_rank_a] == classes[expected_rank_b];
                    if (expected_issue) begin
                        last_response_edge = elapsed_edges + sampled_latency;
                    end
                    slots_scanned++;
                end
            end

            expected_return = expected_issue;
            expected_overlap = driven_overlap;
            if (active && sampled_latency != 0) begin
                expected_return = expected_valid_pipeline[sampled_latency-1];
                expected_overlap = expected_hit_pipeline[sampled_latency-1];
            end
            if (expected_return) begin
                row_hit = row_hit || expected_overlap;
            end

            // Resolve the row after its scan and its last expected reply.
            row_finished = active && slots_scanned == expected_rank_a && elapsed_edges >= last_response_edge;
            expected_kill = row_finished && row_hit;
            chk_edge_handshakes:
            assert ({dut_pair_vld, dut_ovl_vld, dut_kill_we, dut_sup_done} ===
                    {expected_issue, expected_return, expected_kill, expected_done_at_edge})
            else begin
                error_count++;
                $error("delay=%0d edge=%0d issue/return/kill/done: expected %b/%b/%b/%b, got %b/%b/%b/%b",
                       response_latency, elapsed_edges, expected_issue, expected_return,
                       expected_kill, expected_done_at_edge, dut_pair_vld, dut_ovl_vld, dut_kill_we, dut_sup_done);
            end

            if (active && dut_pair_vld === 1'b1) begin
                issued_pairs++;
            end
            if (expected_return) begin
                chk_overlap_result:
                assert (dut_overlap === expected_overlap)
                else begin
                    error_count++;
                    $error("delay=%0d edge=%0d overlap: expected %b, got %b",
                           sampled_latency, elapsed_edges, expected_overlap, dut_overlap);
                end
                if (!interrupt_tensor && dut_ovl_vld === 1'b1 && dut_overlap === expected_overlap) begin
                    seen_reply_latencies[sampled_latency] = 1'b1;
                    seen_overlaps[dut_overlap] = 1'b1;
                end
            end
            if (expected_kill) begin
                chk_kill_rank:
                assert ({dut_kill_rank, live_keep[dut_kill_rank]} === {expected_rank_a[4:0], 1'b1})
                else begin
                    error_count++;
                    $error("edge=%0d kill rank/keep: expected %0d/1, got %0d/%b",
                           elapsed_edges, expected_rank_a, dut_kill_rank, live_keep[dut_kill_rank]);
                end
            end

            if (row_finished) begin
                expected_keep[expected_rank_a] = !expected_kill;
                if (!interrupt_tensor && dut_kill_we === expected_kill) begin
                    seen_decisions[dut_kill_we] = 1'b1;
                end
                expected_done = expected_rank_a == sampled_count - 1;
                active = !expected_done;
                expected_rank_a++;
                slots_scanned = 0;
                last_response_edge = 0;
                row_hit = 1'b0;
            end
            if (accept_start) begin
                sampled_count = int'(dut_cand_cnt);
                sampled_threshold = dut_iou_thr;
                sampled_latency = response_latency;
                elapsed_edges = 0;
                issued_pairs = 0;
                expected_rank_a = 1;
                slots_scanned = 0;
                last_response_edge = 0;
                row_hit = 1'b0;
                for (int rank = 0; rank < MAX_CANDIDATES; rank++) begin
                    expected_keep[rank] = rank < sampled_count;
                end
                active = sampled_count > 1;
                expected_done = !active;
            end

            expected_valid_pipeline = {expected_valid_pipeline[MAX_LATENCY-2:0], expected_issue};
            expected_hit_pipeline = {expected_hit_pipeline[MAX_LATENCY-2:0], expected_issue & driven_overlap};
            previous_cand_end = dut_cand_end;
            expected_done_at_edge = expected_done;

            #0.1;
            chk_sampled_threshold_and_done:
            assert ({dut_iou_thr_s, dut_sup_done} === {sampled_threshold, expected_done})
            else begin
                error_count++;
                $error("delay=%0d edge=%0d threshold/done: expected %0d/%b, got %0d/%b",
                       response_latency, elapsed_edges, sampled_threshold,
                       expected_done, dut_iou_thr_s, dut_sup_done);
            end
            chk_keep_mask:
            assert (live_keep === expected_keep)
            else begin
                error_count++;
                $error("edge=%0d keep mask: expected %h, got %h",
                       elapsed_edges, expected_keep, live_keep);
            end

            if (expected_done && dut_sup_done === 1'b1) begin
                completions++;
                case (sampled_count)
                    0: seen_counts[0] = 1'b1;
                    1: seen_counts[1] = 1'b1;
                    MAX_CANDIDATES: seen_counts[2] = 1'b1;
                endcase
                if (issued_pairs > max_issues_per_tensor) begin
                    max_issues_per_tensor = issued_pairs;
                end
            end
        end
    end

    task automatic drive_tensor(
        input int hold_cycles,
        input int threshold_cycle,
        input logic [7:0] updated_threshold
    );
        load_candidates = 1'b1;
        dut_cand_end = 1'b1;
        @(negedge clk_sys);
        load_candidates = 1'b0;

        if (interrupt_tensor) begin
            driven_overlap = suppression_drv.drive_overlap();
            @(negedge clk_sys);
            #2;
            dut_rst = 1'b1;
            dut_cand_end = 1'b0;
            dut_cand_cnt = '0;
            @(negedge clk_sys);
            #2;
            dut_rst = 1'b0;
            repeat (MAX_LATENCY + 1) @(negedge clk_sys);
        end
        else begin
            int cycle, rank_count, completion_limit;
            bit saw_done;

            rank_count = int'(dut_cand_cnt);
            completion_limit = (rank_count > 1)
                ? (rank_count - 1) * (rank_count + 2 * response_latency) / 2 : 0;
            cycle = 0;
            saw_done = 1'b0;
            do begin
                saw_done = saw_done || (dut_sup_done === 1'b1);
                if (!saw_done && cycle >= completion_limit) begin
                    $fatal(1, "cand_cnt=%0d delay=%0d: completion timed out after %0d clocks",
                           dut_cand_cnt, response_latency, cycle);
                end
                if (cycle == hold_cycles - 1) begin
                    dut_cand_end = 1'b0;
                end
                if (cycle == threshold_cycle) begin
                    dut_iou_thr = updated_threshold;
                end
                driven_overlap = suppression_drv.drive_overlap();
                @(negedge clk_sys);
                cycle++;
            end while (!saw_done || cycle < hold_cycles || cycle <= threshold_cycle);

            // Let the reply pipeline drain before changing its selected latency.
            repeat (MAX_LATENCY) @(negedge clk_sys);
        end
    endtask

    initial begin : scenario
        int seed, selected_seed;

        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end
        seed = RANDOM_SEED;
        if ($value$plusargs("SEED=%d", seed) && $isunknown(seed)) begin
            $fatal(1, "SEED must be an integer");
        end
        selected_seed = seed;
        seed = $urandom(seed);
        $display("tb_suppression_engine iterations=%0d seed=%0d", ITERATION_COUNT, selected_seed);
        suppression_drv = new();

        #2;
        dut_rst = 1'b1;
        repeat (2) @(negedge clk_sys);
        dut_rst = 1'b0;

        suppression_drv.drive_values();
        classes[0] = suppression_drv.drive_class();
        classes[1] = classes[0];
        dut_cand_cnt = 6'd2;
        dut_iou_thr = suppression_drv.iou_thr;
        response_latency = MAX_LATENCY;
        interrupt_tensor = 1'b1;
        drive_tensor(2, 0, suppression_drv.updated_iou_thr);
        interrupt_tensor = 1'b0;

        for (int iteration = 0; iteration < ITERATION_COUNT; iteration++) begin
            suppression_drv.drive_values();
            dut_cand_cnt = suppression_drv.cand_cnt;
            dut_iou_thr = suppression_drv.iou_thr;
            response_latency = int'(suppression_drv.response_latency);
            for (int rank = 0; rank < dut_cand_cnt; rank++) begin
                classes[rank] = suppression_drv.drive_class();
            end
            drive_tensor(suppression_drv.end_hold_cycles, suppression_drv.threshold_update_cycle,
                         suppression_drv.updated_iou_thr);
        end

        chk_tensor_completion_counts:
        assert (completions == ITERATION_COUNT && interruptions == 1)
        else begin
            error_count++;
            $error("ITERATION_COUNT=%0d completions/interruptions: expected %0d/1, got %0d/%0d",
                   ITERATION_COUNT, ITERATION_COUNT, completions, interruptions);
        end
        if (error_count != 0) begin
            $fatal(1, "Suppression engine test failed with %0d errors", error_count);
        end
        $display("tb_suppression_engine passed %0d random tensors", completions);
        $display("Coverage reply_latency[4:0]=%b counts{32,1,0}=%b overlaps{hit,miss}=%b decisions{kill,keep}=%b max_issues_per_tensor=%0d",
                 seen_reply_latencies, seen_counts, seen_overlaps, seen_decisions, max_issues_per_tensor);
        $finish(0);
    end

    suppression_engine dut (
        .clk_sys(clk_sys),
        .rst(dut_rst),
        .cand_end(dut_cand_end),
        .iou_thr(dut_iou_thr),
        .cand_cnt(dut_cand_cnt),
        .rd_rank_a(dut_rd_rank_a),
        .rd_rank_b(dut_rd_rank_b),
        .cls_a(dut_cls_a),
        .cls_b(dut_cls_b),
        .keep_b(dut_keep_b),
        .pair_vld(dut_pair_vld),
        .iou_thr_s(dut_iou_thr_s),
        .ovl_vld(dut_ovl_vld),
        .overlap(dut_overlap),
        .kill_we(dut_kill_we),
        .kill_rank(dut_kill_rank),
        .sup_done(dut_sup_done)
    );
endmodule
`default_nettype wire
