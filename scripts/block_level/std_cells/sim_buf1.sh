#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f buf1.f -o "$REPO_ROOT/output/buf1.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp buf1.vvp
