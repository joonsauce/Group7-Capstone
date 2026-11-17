`timescale 1ns / 1ps

`celldefine
module xnor2 (
    Y,
    A,
    B
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A;
    input B;

    supply1 VPWR;
    supply0 VGND;

    `ifdef SIM_DELAY
        assign #PROP_DELAY Y = (VGND == 0 && VPWR == 1) ? (~(A ^ B)) : 0;
    `else
        assign Y = (VGND == 0 && VPWR == 1) ? (~(A ^ B)) : 0;
    `endif

endmodule
`endcelldefine
