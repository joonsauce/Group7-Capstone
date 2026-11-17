`timescale 1ns / 1ps

// Combined cell: 3x mux2
`celldefine
module mux4 (
    Y,
    A0,
    A1,
    A2,
    A3,
    S0,
    S1
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A0;
    input A1;
    input A2;
    input A3;
    input S0;
    input S1;

    wire lo;
    wire hi;

    mux2 #(.PROP_DELAY(PROP_DELAY)) u_mux2_lo (
        .Y(lo),
        .A0(A0),
        .A1(A1),
        .S(S0)
    );

    mux2 #(.PROP_DELAY(PROP_DELAY)) u_mux2_hi (
        .Y(hi),
        .A0(A2),
        .A1(A3),
        .S(S0)
    );

    mux2 #(.PROP_DELAY(PROP_DELAY)) u_mux2_out (
        .Y(Y),
        .A0(lo),
        .A1(hi),
        .S(S1)
    );

endmodule
`endcelldefine
