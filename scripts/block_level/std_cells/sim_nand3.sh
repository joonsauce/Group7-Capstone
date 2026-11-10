#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f nand3.f -o "$REPO_ROOT/output/nand3.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp nand3.vvp
