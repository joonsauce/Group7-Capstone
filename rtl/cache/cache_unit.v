module cache_unit #(
    parameter REGISTER_WIDTH=64,
    parameter REGISTER_COUNT=64,
    parameter PORT_COUNT=2
) (
    input clk,
    input [PORT_COUNT-1:0] wr_en,
    input [PORT_COUNT-1:0] rd_en,
    input [PORT_COUNT-1:0] [$clog2(REGISTER_COUNT)-1:0] addr,
    input [PORT_COUNT-1:0] [REGISTER_WIDTH-1:0] data_in,
    output reg [PORT_COUNT-1:0] [REGISTER_WIDTH-1:0] data_out
);

    reg [REGISTER_WIDTH-1:0] mem [0:$clog2(REGISTER_COUNT)-1];

    always @(posedge clk) begin
        for (int p = 0; p < PORT_COUNT; p++) begin
            if (rd_en[p]) begin
                data_out[p] <= mem[addr[p]];
            end
            else if (wr_en[p]) begin
                mem[addr[p]] <= data_in[p];
            end
            else begin
                data_out[p] <= 0;
            end
        end
    end

endmodule