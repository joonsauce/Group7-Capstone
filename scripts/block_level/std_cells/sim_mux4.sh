#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f mux4.f -o "$REPO_ROOT/output/mux4.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp mux4.vvp
