`timescale 1ns / 1ps
`default_nettype none

// Reset synchronizer (control unit, section 5.6: RST-01 to RST-04)
// rst_dst asserts as soon as rst asserts, and releases after N_SYNC clk_dst edges.
module reset_sync #(
    parameter integer N_SYNC = 2
) (
    input  wire clk_dst,
    input  wire rst,                        // top-level reset
    output wire rst_dst
);
    (* ASYNC_REG = "TRUE" *) reg [N_SYNC-1:0] rst_ff;   // RST-04

    always @(posedge clk_dst or posedge rst) begin
        if (rst)
            rst_ff <= {N_SYNC{1'b1}};                    // RST-02: no clock edge needed
        else
            rst_ff <= {rst_ff[N_SYNC-2:0], 1'b0};        // RST-03: release after N_SYNC edges
    end

    assign rst_dst = rst_ff[N_SYNC-1];
endmodule
`default_nettype wire
