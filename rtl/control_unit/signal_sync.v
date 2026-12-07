`timescale 1ns / 1ps
`default_nettype none

// Signal synchronizer (control unit, section 5.4: SYN-01 to SYN-07)
// Brings one single-bit signal into the clk_dst domain through N_SYNC flip-flops.
module signal_sync #(
    parameter integer N_SYNC = 2            // SYN-02, SYN-03: at least 2, set by parameter
) (
    input  wire clk_dst,
    input  wire rst,                        // rst_dst of the destination domain
    input  wire sync_in,
    output wire sync_out
);
    // SYN-04: keep the flip-flops together and unoptimized.
    // ASYNC_REG is the Xilinx name; other tools ignore it, so add their
    // equivalent constraint if a different FPGA is chosen.
    (* ASYNC_REG = "TRUE" *) reg [N_SYNC-1:0] sync_ff;

    always @(posedge clk_dst or posedge rst) begin
        if (rst)
            sync_ff <= {N_SYNC{1'b0}};                   // SYN-07
        else
            sync_ff <= {sync_ff[N_SYNC-2:0], sync_in};   // SYN-01
    end

    assign sync_out = sync_ff[N_SYNC-1];
endmodule
`default_nettype wire
