#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f iou.f -o "$REPO_ROOT/output/iou.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp iou.vvp &> "$REPO_ROOT/output/iou.log"

if grep -qE "ERROR|FATAL" "$REPO_ROOT/output/iou.log"; then
    echo "SIMULATION FAILED!"
else
    echo "Test PASSED!"
fi

cd "$OLDPWD"