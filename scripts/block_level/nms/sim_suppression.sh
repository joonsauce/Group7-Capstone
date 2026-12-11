#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f suppression.f -o "$REPO_ROOT/output/suppression.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp suppression.vvp &> "$REPO_ROOT/output/suppression.log"

if grep -qE "ERROR|FATAL" "$REPO_ROOT/output/suppression.log"; then
    echo "SIMULATION FAILED!"
else
    echo "Test PASSED!"
fi

cd "$OLDPWD"