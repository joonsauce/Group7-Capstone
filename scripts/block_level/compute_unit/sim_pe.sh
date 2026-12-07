#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f pe.f -o "$REPO_ROOT/output/pe.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp pe.vvp
