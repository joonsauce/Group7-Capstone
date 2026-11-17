class buf1_driver;
    bit a;

    function new();
        this.drive_values();
    endfunction

    function void drive_values();
        this.a = $urandom;
    endfunction
endclass
