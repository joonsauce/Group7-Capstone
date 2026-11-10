class mux8_driver;
    bit a0;
    bit a1;
    bit a2;
    bit a3;
    bit a4;
    bit a5;
    bit a6;
    bit a7;
    bit s0;
    bit s1;
    bit s2;
    localparam int NUM_INPUTS = 11;

    function new();
        this.drive_values();
    endfunction

    // Random stimulus (kept from the and2 template)
    function void drive_values();
        this.a0 = $urandom;
        this.a1 = $urandom;
        this.a2 = $urandom;
        this.a3 = $urandom;
        this.a4 = $urandom;
        this.a5 = $urandom;
        this.a6 = $urandom;
        this.a7 = $urandom;
        this.s0 = $urandom;
        this.s1 = $urandom;
        this.s2 = $urandom;
    endfunction

    // Exhaustive stimulus: bit k of idx drives input k (a0, a1, a2, a3, a4, a5, a6, a7, s0, s1, s2)
    function void set_values(int unsigned idx);
        this.a0 = (idx >> 0) & 1;
        this.a1 = (idx >> 1) & 1;
        this.a2 = (idx >> 2) & 1;
        this.a3 = (idx >> 3) & 1;
        this.a4 = (idx >> 4) & 1;
        this.a5 = (idx >> 5) & 1;
        this.a6 = (idx >> 6) & 1;
        this.a7 = (idx >> 7) & 1;
        this.s0 = (idx >> 8) & 1;
        this.s1 = (idx >> 9) & 1;
        this.s2 = (idx >> 10) & 1;
    endfunction
endclass
