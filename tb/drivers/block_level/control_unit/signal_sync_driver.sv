class signal_sync_driver;
    bit sync_in;            // next value for sync_in
    int phase_pct;          // when to change it, as % of a clock period after a rising edge
    int hold_cycles;        // clk_dst cycles to hold the value afterwards (SYN-05: at least 2)

    function void drive_values(bit current);
        this.sync_in     = ~current;                 // always a change, so latency can be measured
        this.phase_pct   = $urandom_range(5, 95);    // stay clear of the clock edge itself
        this.hold_cycles = $urandom_range(2, 6);
    endfunction
endclass
