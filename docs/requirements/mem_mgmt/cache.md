# Cache Requirements

## Input Pins
- clk: cache access clk (maximum x Hz frequency)
- rst: falling-edge triggered reset
- req\[N:0]: requests from N compute units

## Output Pins
- ack \[N:0]: acknowledges to N compute units