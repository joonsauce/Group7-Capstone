class and4_driver;
    bit a;
    bit b;
    bit c;
    bit d;

    function new();
        this.drive_values();
    endfunction

    function void drive_values();
        this.a = $urandom;
        this.b = $urandom;
        this.c = $urandom;
        this.d = $urandom;
    endfunction
endclass
