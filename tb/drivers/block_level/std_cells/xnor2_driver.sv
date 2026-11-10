class xnor2_driver;
    bit a;
    bit b;
    localparam int NUM_INPUTS = 2;

    function new();
        this.drive_values();
    endfunction

    // Random stimulus (kept from the and2 template)
    function void drive_values();
        this.a = $urandom;
        this.b = $urandom;
    endfunction

    // Exhaustive stimulus: bit k of idx drives input k (a, b)
    function void set_values(int unsigned idx);
        this.a = (idx >> 0) & 1;
        this.b = (idx >> 1) & 1;
    endfunction
endclass
