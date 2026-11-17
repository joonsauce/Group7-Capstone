`timescale 1ns / 1ps

`celldefine
module mux2 (
    Y,
    A0,
    A1,
    S
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A0;
    input A1;
    input S;

    supply1 VPWR;
    supply0 VGND;

    `ifdef SIM_DELAY
        assign #PROP_DELAY Y = (VGND == 0 && VPWR == 1) ? (S ? A1 : A0) : 0;
    `else
        assign Y = (VGND == 0 && VPWR == 1) ? (S ? A1 : A0) : 0;
    `endif

endmodule
`endcelldefine
