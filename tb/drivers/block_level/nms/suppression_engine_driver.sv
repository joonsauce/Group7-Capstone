class suppression_engine_driver;
    bit [5:0] cand_cnt;
    bit [7:0] iou_thr;
    bit [7:0] updated_iou_thr;
    bit [2:0] response_latency;
    int unsigned end_hold_cycles;
    int unsigned threshold_update_cycle;

    local bit [63:0] class_pool;
    local int unsigned class_count;

    function void drive_values();
        this.cand_cnt = $urandom_range(32, 0);
        this.iou_thr = $urandom_range(255, 0);
        this.updated_iou_thr = this.iou_thr ^ $urandom_range(255, 1);
        this.response_latency = $urandom_range(4, 0);
        this.end_hold_cycles = $urandom_range(4, 1);
        this.threshold_update_cycle = $urandom_range(3, 0);

        // A small random pool makes repeated classes common in a tensor.
        this.class_pool = {$urandom(), $urandom()};
        this.class_count = $urandom_range(8, 1);
    endfunction

    function bit [6:0] drive_class();
        int unsigned slot;

        slot = $urandom_range(this.class_count - 1, 0);
        return this.class_pool[8 * slot +: 7];
    endfunction

    function bit drive_overlap();
        return $urandom_range(1, 0);
    endfunction
endclass
