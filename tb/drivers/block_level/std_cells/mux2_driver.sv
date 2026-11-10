class mux2_driver;
    bit a0;
    bit a1;
    bit s;
    localparam int NUM_INPUTS = 3;

    function new();
        this.drive_values();
    endfunction

    // Random stimulus (kept from the and2 template)
    function void drive_values();
        this.a0 = $urandom;
        this.a1 = $urandom;
        this.s = $urandom;
    endfunction

    // Exhaustive stimulus: bit k of idx drives input k (a0, a1, s)
    function void set_values(int unsigned idx);
        this.a0 = (idx >> 0) & 1;
        this.a1 = (idx >> 1) & 1;
        this.s = (idx >> 2) & 1;
    endfunction
endclass
