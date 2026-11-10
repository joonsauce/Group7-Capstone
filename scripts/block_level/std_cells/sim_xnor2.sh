#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f xnor2.f -o "$REPO_ROOT/output/xnor2.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp xnor2.vvp
