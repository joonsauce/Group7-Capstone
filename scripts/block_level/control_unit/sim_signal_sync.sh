#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f signal_sync.f -o "$REPO_ROOT/output/signal_sync.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp signal_sync.vvp &> "$REPO_ROOT/output/signal_sync.log"

if [ ! -s "$REPO_ROOT/output/signal_sync.log" ] || grep -qE "ERROR|FATAL" "$REPO_ROOT/output/signal_sync.log"; then
    echo "SIMULATION FAILED!"
else
    echo "Test PASSED!"
fi

cd "$OLDPWD"
