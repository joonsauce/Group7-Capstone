`timescale 1ns / 1ps

// Combined cell: 3x or2 (balanced tree)
`celldefine
module or4 (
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

    or2 #(.PROP_DELAY(PROP_DELAY)) u_or2_0 (
        .Y(ab),
        .A(A),
        .B(B)
    );

    or2 #(.PROP_DELAY(PROP_DELAY)) u_or2_1 (
        .Y(cd),
        .A(C),
        .B(D)
    );

    or2 #(.PROP_DELAY(PROP_DELAY)) u_or2_2 (
        .Y(Y),
        .A(ab),
        .B(cd)
    );

endmodule
`endcelldefine
