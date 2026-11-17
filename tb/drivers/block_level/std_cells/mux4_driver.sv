class mux4_driver;
    bit a0;
    bit a1;
    bit a2;
    bit a3;
    bit s0;
    bit s1;

    function new();
        this.drive_values();
    endfunction

    function void drive_values();
        this.a0 = $urandom;
        this.a1 = $urandom;
        this.a2 = $urandom;
        this.a3 = $urandom;
        this.s0 = $urandom;
        this.s1 = $urandom;
    endfunction
endclass
