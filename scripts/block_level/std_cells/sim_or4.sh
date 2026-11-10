#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f or4.f -o "$REPO_ROOT/output/or4.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp or4.vvp
