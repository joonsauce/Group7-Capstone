class and4_driver;
    bit a;
    bit b;
    bit c;
    bit d;
    localparam int NUM_INPUTS = 4;

    function new();
        this.drive_values();
    endfunction

    // Random stimulus (kept from the and2 template)
    function void drive_values();
        this.a = $urandom;
        this.b = $urandom;
        this.c = $urandom;
        this.d = $urandom;
    endfunction

    // Exhaustive stimulus: bit k of idx drives input k (a, b, c, d)
    function void set_values(int unsigned idx);
        this.a = (idx >> 0) & 1;
        this.b = (idx >> 1) & 1;
        this.c = (idx >> 2) & 1;
        this.d = (idx >> 3) & 1;
    endfunction
endclass
