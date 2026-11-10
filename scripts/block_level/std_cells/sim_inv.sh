#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f inv.f -o "$REPO_ROOT/output/inv.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp inv.vvp
