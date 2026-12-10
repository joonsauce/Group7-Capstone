class systolic_array_driver;
    logic [447:0]       activation_grid;
    logic [447:0]       bias_grid;
    logic [255:0]       weight_grid;
    logic signed [63:0] activation;
    logic signed [63:0] weight;
    logic signed [63:0] addend;
    logic               weight_buf_en;
    logic               weight_shift_en;

    function new();
        this.reset();
    endfunction

    function void reset();
        this.activation      = '0;
        this.weight          = '0;
        this.addend          = '0;
        this.weight_buf_en   = 1'b0;
        this.weight_shift_en = 1'b0;
        this.activation_grid = '0;
        this.bias_grid       = '0;
        this.weight_grid     = '0;
    endfunction

    // Generate a packed 4x4 matrix of random 16-bit signed values
    // Element (r, c) occupies bits [(r*4 + c)*16 +: 16]
    function logic [255:0] random_matrix();
        logic [255:0] matrix;
        matrix = '0;
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) begin
                matrix[(r*4 + c)*16 +: 16] = $urandom();
            end
        end
        return matrix;
    endfunction

    function void random_activation();
        set_activation_input(random_matrix());
    endfunction

    function void random_bias();
        set_bias_input(random_matrix());
    endfunction

    // Set the 4x4 weight matrix from a packed 256-bit vector
    function void set_weights(input logic [255:0] val);
        this.weight_grid = val;
    endfunction

    // Set the skewed activation matrix from a packed 256-bit vector
    function void set_activation_input(input logic [255:0] val);
        logic [447:0] tmp;
        tmp = '0;
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) begin
                tmp[(r*7 + (3-r+c))*16 +: 16] = val[((3-c)*4 + r)*16 +: 16];
            end
        end
        this.activation_grid = tmp;
    endfunction

    // Set the skewed bias matrix from a packed 256-bit vector
    function void set_bias_input(input logic [255:0] val);
        logic [447:0] tmp;
        tmp = '0;
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) begin
                tmp[(r*7 + (3-r+c))*16 +: 16] = val[((3-c)*4 + r)*16 +: 16];
            end
        end
        this.bias_grid = tmp;
    endfunction

    function void shift_activation_grid_right();
        logic [447:0] tmp;
        tmp = this.activation_grid;
        for (int r = 0; r < 4; r++) begin
            for (int c = 6; c > 0; c--) begin
                tmp[(r*7 + c)*16 +: 16] = tmp[(r*7 + c - 1)*16 +: 16];
            end
            tmp[(r*7)*16 +: 16] = 16'sd0;
        end
        this.activation_grid = tmp;
    endfunction

    function void shift_bias_grid_right();
        logic [447:0] tmp;
        tmp = this.bias_grid;
        for (int r = 0; r < 4; r++) begin
            for (int c = 6; c > 0; c--) begin
                tmp[(r*7 + c)*16 +: 16] = tmp[(r*7 + c - 1)*16 +: 16];
            end
            tmp[(r*7)*16 +: 16] = 16'sd0;
        end
        this.bias_grid = tmp;
    endfunction

    function logic signed [63:0] pack_weight_row(input int row);
        logic [255:0]       tmp;
        logic signed [63:0] packed_val;
        tmp        = this.weight_grid;
        packed_val = '0;
        for (int c = 0; c < 4; c++) begin
            packed_val[c*16 +: 16] = tmp[(row*4 + c)*16 +: 16];
        end
        return packed_val;
    endfunction

    function logic signed [63:0] pack_activation_col(input int col);
        logic [447:0]       tmp;
        logic signed [63:0] packed_val;
        tmp        = this.activation_grid;
        packed_val = '0;
        for (int r = 0; r < 4; r++) begin
            packed_val[r*16 +: 16] = tmp[(r*7 + col)*16 +: 16];
        end
        return packed_val;
    endfunction

    function logic signed [63:0] pack_bias_col(input int col);
        logic [447:0]       tmp;
        logic signed [63:0] packed_val;
        tmp        = this.bias_grid;
        packed_val = '0;
        for (int r = 0; r < 4; r++) begin
            packed_val[r*16 +: 16] = tmp[(r*7 + col)*16 +: 16];
        end
        return packed_val;
    endfunction

    // Presents the next cycle of activations and biases to the array
    function void next_inputs();
        this.activation = pack_activation_col(6);
        this.addend     = pack_bias_col(6);
        shift_activation_grid_right();
        shift_bias_grid_right();
    endfunction

    // Presents the next row of weights to the array (bottom row first)
    function void next_weights();
        logic [255:0] tmp;
        this.weight = pack_weight_row(3);
        tmp         = this.weight_grid;
        for (int r = 3; r > 0; r--) begin
            for (int c = 0; c < 4; c++) begin
                tmp[(r*4 + c)*16 +: 16] = tmp[((r-1)*4 + c)*16 +: 16];
            end
        end

        // Clear top row
        for (int c = 0; c < 4; c++) begin
            tmp[c*16 +: 16] = 16'sd0;
        end
        this.weight_grid = tmp;
    endfunction

endclass
