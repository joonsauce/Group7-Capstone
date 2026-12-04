#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f top_k.f -o "$REPO_ROOT/output/top_k.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp top_k.vvp &> "$REPO_ROOT/output/top_k.log"

if grep -qE "ERROR|FATAL" "$REPO_ROOT/output/top_k.log"; then
    echo "SIMULATION FAILED!"
else
    echo "Test PASSED!"
fi

cd "$OLDPWD"