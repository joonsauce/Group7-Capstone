`timescale 1ns / 1ps

// Combined cell: 2x xor2
`celldefine
module xor3 (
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

    xor2 #(.PROP_DELAY(PROP_DELAY)) u_xor2_0 (
        .Y(ab),
        .A(A),
        .B(B)
    );

    xor2 #(.PROP_DELAY(PROP_DELAY)) u_xor2_1 (
        .Y(Y),
        .A(ab),
        .B(C)
    );

endmodule
`endcelldefine
