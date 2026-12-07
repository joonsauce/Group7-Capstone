module systolic_array #(
    parameter ROWS   = 4,
    parameter COLS   = 4,
    parameter DATA_W = 16,
    parameter ACC_W  = 64
)(
    input wire ick_sa_clk,
    input wire ictl_sa_rst,

    // Control signals
    input wire ictl_weight_buf_en,
    input wire ictl_weight_shift_en,

    // Data inputs (packed 1D vectors for Verilog-2001 compatibility)
    input wire signed [ROWS*DATA_W-1:0] idat_activation,
    input wire signed [COLS*DATA_W-1:0] idat_weight,
    input wire signed [COLS*DATA_W-1:0] idat_addend,

    // Data outputs
    output wire signed [COLS*ACC_W-1:0] odat_result
);

    // Inter-PE routing wires
    // Activations flow left-to-right across columns
    wire signed [DATA_W-1:0] act_wire [0:ROWS-1][0:COLS];
    // Weights and partial sums flow top-to-bottom across rows
    wire signed [DATA_W-1:0] weight_wire [0:ROWS][0:COLS-1];
    wire signed [ACC_W-1:0]  psum_wire   [0:ROWS][0:COLS-1];

    genvar r, c;
    generate
        // Drive left-edge activation inputs
        for (r = 0; r < ROWS; r = r + 1) begin : gen_act_in
            assign act_wire[r][0] = idat_activation[r*DATA_W +: DATA_W];
        end

        // Drive top-edge weight/addend inputs and bottom-edge result outputs
        for (c = 0; c < COLS; c = c + 1) begin : gen_col_io
            wire signed [DATA_W-1:0] addend_col;
            assign addend_col        = idat_addend[c*DATA_W +: DATA_W];
            assign weight_wire[0][c] = idat_weight[c*DATA_W +: DATA_W];
            assign psum_wire[0][c]   = {{(ACC_W-DATA_W){addend_col[DATA_W-1]}}, addend_col};
            assign odat_result[c*ACC_W +: ACC_W] = psum_wire[ROWS][c];
        end

        // Instantiate 2D grid of PEs
        for (r = 0; r < ROWS; r = r + 1) begin : gen_row
            for (c = 0; c < COLS; c = c + 1) begin : gen_col
                pe #(
                    .DATA_W(DATA_W),
                    .ACC_W(ACC_W)
                ) u_pe (
                    .ick_sa_clk           (ick_sa_clk),
                    .ictl_sa_rst          (ictl_sa_rst),
                    .idat_activation      (act_wire[r][c]),
                    .idat_weight          (weight_wire[r][c]),
                    .idat_addend          (psum_wire[r][c]),
                    .ictl_weight_buf_en   (ictl_weight_buf_en),
                    .ictl_weight_shift_en (ictl_weight_shift_en),
                    .odat_activation      (act_wire[r][c+1]),
                    .odat_weight          (weight_wire[r+1][c]),
                    .odat_result          (psum_wire[r+1][c])
                );
            end
        end
    endgenerate

endmodule
