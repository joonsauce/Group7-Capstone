#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f and4.f -o "$REPO_ROOT/output/and4.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp and4.vvp
