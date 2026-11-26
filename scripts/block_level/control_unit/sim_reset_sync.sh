#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f reset_sync.f -o "$REPO_ROOT/output/reset_sync.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp reset_sync.vvp &> "$REPO_ROOT/output/reset_sync.log"

if [ ! -s "$REPO_ROOT/output/reset_sync.log" ] || grep -qE "ERROR|FATAL" "$REPO_ROOT/output/reset_sync.log"; then
    echo "SIMULATION FAILED!"
else
    echo "Test PASSED!"
fi

cd "$OLDPWD"
