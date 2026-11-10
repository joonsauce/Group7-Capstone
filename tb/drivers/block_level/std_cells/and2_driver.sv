class and2_driver;    
    bit a;
    bit b;

    function new();
        this.drive_values();
    endfunction

    function void drive_values();
        this.a = $urandom;
        this.b = $urandom;
    endfunction
endclass