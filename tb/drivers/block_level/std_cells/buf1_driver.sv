class buf1_driver;
    bit a;
    localparam int NUM_INPUTS = 1;

    function new();
        this.drive_values();
    endfunction

    // Random stimulus (kept from the and2 template)
    function void drive_values();
        this.a = $urandom;
    endfunction

    // Exhaustive stimulus: bit k of idx drives input k (a)
    function void set_values(int unsigned idx);
        this.a = (idx >> 0) & 1;
    endfunction
endclass
