`timescale 1ns / 1ps

// Combined cell: 2x and2
`celldefine
module and3 (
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

    and2 #(.PROP_DELAY(PROP_DELAY)) u_and2_0 (
        .Y(ab),
        .A(A),
        .B(B)
    );

    and2 #(.PROP_DELAY(PROP_DELAY)) u_and2_1 (
        .Y(Y),
        .A(ab),
        .B(C)
    );

endmodule
`endcelldefine
