`timescale 1ns / 1ps

// Combined cell: or3 + inv
`celldefine
module nor3 (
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

    wire abc;

    or3 #(.PROP_DELAY(PROP_DELAY)) u_or3 (
        .Y(abc),
        .A(A),
        .B(B),
        .C(C)
    );

    inv #(.PROP_DELAY(PROP_DELAY)) u_inv (
        .Y(Y),
        .A(abc)
    );

endmodule
`endcelldefine
