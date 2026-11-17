`timescale 1ns / 1ps

// Combined cell: 3x and2 (balanced tree)
`celldefine
module and4 (
    Y,
    A,
    B,
    C,
    D
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A;
    input B;
    input C;
    input D;

    wire ab;
    wire cd;

    and2 #(.PROP_DELAY(PROP_DELAY)) u_and2_0 (
        .Y(ab),
        .A(A),
        .B(B)
    );

    and2 #(.PROP_DELAY(PROP_DELAY)) u_and2_1 (
        .Y(cd),
        .A(C),
        .B(D)
    );

    and2 #(.PROP_DELAY(PROP_DELAY)) u_and2_2 (
        .Y(Y),
        .A(ab),
        .B(cd)
    );

endmodule
`endcelldefine
