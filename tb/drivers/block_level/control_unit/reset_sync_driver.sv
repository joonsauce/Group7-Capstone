class reset_sync_driver;
    int  assert_pct;        // when rst goes HI, as % of a clock period after a rising edge
    int  release_pct;       // when rst goes LO, as % of a clock period after a rising edge
    int  assert_cycles;     // how many clk_dst cycles rst stays HI
    bit  stop_clock;        // 1 = stop clk_dst while rst is asserted (RST-02 with no clock)

    function void drive_values();
        this.assert_pct    = $urandom_range(5, 95);
        this.release_pct   = $urandom_range(5, 95);
        this.assert_cycles = $urandom_range(1, 5);
        this.stop_clock    = ($urandom_range(0, 3) == 0);   // about 1 in 4 iterations
    endfunction
endclass
