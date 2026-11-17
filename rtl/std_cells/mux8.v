`timescale 1ns / 1ps

// Combined cell: 2x mux4 + mux2
`celldefine
module mux8 (
    Y,
    A0,
    A1,
    A2,
    A3,
    A4,
    A5,
    A6,
    A7,
    S0,
    S1,
    S2
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A0;
    input A1;
    input A2;
    input A3;
    input A4;
    input A5;
    input A6;
    input A7;
    input S0;
    input S1;
    input S2;

    wire lo;
    wire hi;

    mux4 #(.PROP_DELAY(PROP_DELAY)) u_mux4_lo (
        .Y(lo),
        .A0(A0),
        .A1(A1),
        .A2(A2),
        .A3(A3),
        .S0(S0),
        .S1(S1)
    );

    mux4 #(.PROP_DELAY(PROP_DELAY)) u_mux4_hi (
        .Y(hi),
        .A0(A4),
        .A1(A5),
        .A2(A6),
        .A3(A7),
        .S0(S0),
        .S1(S1)
    );

    mux2 #(.PROP_DELAY(PROP_DELAY)) u_mux2_out (
        .Y(Y),
        .A0(lo),
        .A1(hi),
        .S(S2)
    );

endmodule
`endcelldefine
