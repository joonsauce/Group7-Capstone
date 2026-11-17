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

    function new();
        this.drive_values();
    endfunction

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
endclass
