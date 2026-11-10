`timescale 1ns / 1ps

// Combined cell: xor2 + inv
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

    wire xor_y;

    xor2 #(.PROP_DELAY(PROP_DELAY)) u_xor2 (
        .Y(xor_y),
        .A(A),
        .B(B)
    );

    inv #(.PROP_DELAY(PROP_DELAY)) u_inv (
        .Y(Y),
        .A(xor_y)
    );

endmodule
`endcelldefine
