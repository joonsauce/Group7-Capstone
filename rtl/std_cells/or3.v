`timescale 1ns / 1ps

// Combined cell: 2x or2
`celldefine
module or3 (
    Y,
    A,
    B,
    C
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A;
    input B;
    input C;

    wire ab;

    or2 #(.PROP_DELAY(PROP_DELAY)) u_or2_0 (
        .Y(ab),
        .A(A),
        .B(B)
    );

    or2 #(.PROP_DELAY(PROP_DELAY)) u_or2_1 (
        .Y(Y),
        .A(ab),
        .B(C)
    );

endmodule
`endcelldefine
