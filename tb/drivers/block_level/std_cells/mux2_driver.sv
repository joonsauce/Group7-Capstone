class mux2_driver;
    bit a0;
    bit a1;
    bit s;

    function new();
        this.drive_values();
    endfunction

    function void drive_values();
        this.a0 = $urandom;
        this.a1 = $urandom;
        this.s = $urandom;
    endfunction
endclass
