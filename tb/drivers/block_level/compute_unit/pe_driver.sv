class pe_driver;
    logic signed [15:0] activation;
    logic signed [15:0] weight;
    logic signed [63:0] addend;
    logic               weight_buf_en;
    logic               weight_shift_en;

    function new();
        this.activation      = '0;
        this.weight          = '0;
        this.addend          = '0;
        this.weight_buf_en   = 1'b0;
        this.weight_shift_en = 1'b0;
    endfunction

    function void drive_values();
        this.activation      = $signed($urandom());
        this.weight          = $signed($urandom());
        this.addend          = $signed({$urandom(), $urandom()});
        this.weight_buf_en   = $urandom_range(0, 1);
        this.weight_shift_en = $urandom_range(0, 1);
    endfunction
endclass
