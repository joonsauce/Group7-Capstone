#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f xor3.f -o "$REPO_ROOT/output/xor3.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp xor3.vvp
