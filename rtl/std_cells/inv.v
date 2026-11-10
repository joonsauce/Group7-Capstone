`timescale 1ns / 1ps

`celldefine
module inv (
    Y,
    A
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A;

    supply1 VPWR;
    supply0 VGND;

    `ifdef SIM_DELAY
        assign #PROP_DELAY Y = (VGND == 0 && VPWR == 1) ? (~A) : 0;
    `else
        assign Y = (VGND == 0 && VPWR == 1) ? (~A) : 0;
    `endif

endmodule
`endcelldefine
