
module pe #(
    parameter DATA_W = 16,
    parameter ACC_W  = 64
)(
    input wire ick_sa_clk,
    input wire ictl_sa_rst,

    // Data inputs
    input wire signed [DATA_W-1:0] idat_activation,
    input wire signed [DATA_W-1:0] idat_weight,
    input wire signed [ACC_W-1:0] idat_addend,

    // Control signals
    input wire ictl_weight_buf_en,
    input wire ictl_weight_shift_en,

    // Data outputs
    output wire signed [DATA_W-1:0] odat_activation,
    output wire signed [DATA_W-1:0] odat_weight,
    output wire signed [ACC_W-1:0] odat_result
);

    // Internal registers
    reg signed [DATA_W-1:0] activation_reg;
    reg signed [DATA_W-1:0] weight_buf;
    reg signed [DATA_W-1:0] weight_reg;
    reg signed [ACC_W-1:0]  result_reg;

    // Multiplier output
    wire signed [(2*DATA_W)-1:0] product;

    // Activation register
    always @(posedge ick_sa_clk or posedge ictl_sa_rst) begin
        if (ictl_sa_rst)
            activation_reg <= 0;
        else
            activation_reg <= idat_activation;
    end

    // Weight buffer
    always @(posedge ick_sa_clk or posedge ictl_sa_rst) begin
        if (ictl_sa_rst)
            weight_buf <= 0;
        else if (ictl_weight_buf_en)
            weight_buf <= idat_weight;
    end

    // Weight register
    always @(posedge ick_sa_clk or posedge ictl_sa_rst) begin
        if (ictl_sa_rst)
            weight_reg <= 0;
        else if (ictl_weight_shift_en)
            weight_reg <= weight_buf;
    end

    // Outputs
    assign odat_activation = activation_reg;
    assign odat_weight = weight_buf;

    // Multiply
    assign product = activation_reg * weight_reg;

    // Accumulate with sign extension and register result
    always @(posedge ick_sa_clk or posedge ictl_sa_rst) begin
        if (ictl_sa_rst)
            result_reg <= 0;
        else
            result_reg <= idat_addend +
                {{(ACC_W-2*DATA_W){product[2*DATA_W-1]}}, product};
    end

    assign odat_result = result_reg;

endmodule
