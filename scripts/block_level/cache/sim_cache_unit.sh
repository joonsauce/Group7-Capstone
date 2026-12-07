#!/bin/bash

WAVE_FLAG=""
if [ "$1" = "-w" ]; then
    WAVE_FLAG="-DWAVE_DUMP"
fi

iverilog -g2012 -f cache_unit.f -o "$REPO_ROOT/output/cache_unit.vvp" $WAVE_FLAG

cd "$REPO_ROOT/output"

vvp cache_unit.vvp &> "$REPO_ROOT/output/cache_unit.log"

if grep -qE "ERROR|FATAL" "$REPO_ROOT/output/cache_unit.log"; then
    echo "SIMULATION FAILED!"
else
    echo "Test PASSED!"
fi

cd "$OLDPWD"