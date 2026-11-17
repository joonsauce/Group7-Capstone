module cache_unit #(
    parameter REGISTER_WIDTH=64,
    parameter REGISTER_COUNT=64
) (
    input clk,
    input rst,
    input wr_en,
    input rd_en,
    input [REGISTER_COUNT-1:0] addr,
    input [REGISTER_WIDTH-1:0] data_in,
    output reg [REGISTER_WIDTH-1:0] data_out
);

    reg [REGISTER_WIDTH-1:0] mem [0:REGISTER_COUNT-1];

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (int i = 0; i < REGISTER_COUNT; i++) begin
                mem[i] <= 0;
            end
            data_out <= 0;
        end
        else begin
            if (rd_en) begin
                data_out <= mem[addr];
            end
            else if (wr_en) begin
                mem[addr] <= data_in;
            end
            else begin
                data_out <= 0;
            end
        end
    end

endmodule