#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

mkdir -p "$REPO_ROOT/output"

iverilog -g2012 -f systolic_array.f -o "$REPO_ROOT/output/systolic_array.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp systolic_array.vvp
