class nand3_driver;
    bit a;
    bit b;
    bit c;
    localparam int NUM_INPUTS = 3;

    function new();
        this.drive_values();
    endfunction

    // Random stimulus (kept from the and2 template)
    function void drive_values();
        this.a = $urandom;
        this.b = $urandom;
        this.c = $urandom;
    endfunction

    // Exhaustive stimulus: bit k of idx drives input k (a, b, c)
    function void set_values(int unsigned idx);
        this.a = (idx >> 0) & 1;
        this.b = (idx >> 1) & 1;
        this.c = (idx >> 2) & 1;
    endfunction
endclass
