#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f mux8.f -o "$REPO_ROOT/output/mux8.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp mux8.vvp
