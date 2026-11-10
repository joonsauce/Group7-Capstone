`timescale 1ns / 1ps

// Combined cell: or2 + inv
`celldefine
module nor2 (
    Y,
    A,
    B
);

    parameter PROP_DELAY = 0.01;

    output Y;
    input A;
    input B;

    wire or_y;

    or2 #(.PROP_DELAY(PROP_DELAY)) u_or2 (
        .Y(or_y),
        .A(A),
        .B(B)
    );

    inv #(.PROP_DELAY(PROP_DELAY)) u_inv (
        .Y(Y),
        .A(or_y)
    );

endmodule
`endcelldefine
