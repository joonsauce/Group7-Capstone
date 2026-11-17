`timescale 1ns / 1ps

// Combined cell: and2 + nand2
`celldefine
module nand3 (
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

    and2 #(.PROP_DELAY(PROP_DELAY)) u_and2 (
        .Y(ab),
        .A(A),
        .B(B)
    );

    nand2 #(.PROP_DELAY(PROP_DELAY)) u_nand2 (
        .Y(Y),
        .A(ab),
        .B(C)
    );

endmodule
`endcelldefine
