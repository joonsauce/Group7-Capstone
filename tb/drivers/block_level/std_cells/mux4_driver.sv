class mux4_driver;
    bit a0;
    bit a1;
    bit a2;
    bit a3;
    bit s0;
    bit s1;
    localparam int NUM_INPUTS = 6;

    function new();
        this.drive_values();
    endfunction

    // Random stimulus (kept from the and2 template)
    function void drive_values();
        this.a0 = $urandom;
        this.a1 = $urandom;
        this.a2 = $urandom;
        this.a3 = $urandom;
        this.s0 = $urandom;
        this.s1 = $urandom;
    endfunction

    // Exhaustive stimulus: bit k of idx drives input k (a0, a1, a2, a3, s0, s1)
    function void set_values(int unsigned idx);
        this.a0 = (idx >> 0) & 1;
        this.a1 = (idx >> 1) & 1;
        this.a2 = (idx >> 2) & 1;
        this.a3 = (idx >> 3) & 1;
        this.s0 = (idx >> 4) & 1;
        this.s1 = (idx >> 5) & 1;
    endfunction
endclass
