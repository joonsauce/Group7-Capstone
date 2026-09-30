# RAM Access Arbiter Requirements

## Input Pins
- clk: memory access clk (maximum x Hz frequency)
- rst: rising-edge triggered reset
- req\[N:0]: requests from N compute units
- mem_addr_in\[N:0][W:0]: RAM address request from N compute units, W bits wide

## Output Pins
- ack \[N:0]: acknowledges to N compute units (rst = 0)
- data: current data to be read (rst = 0)
- mem_addr_out\[M:0][W:0]: RAM address for M access ports, W bits wide (rst = 0)
- mem_rd_en\[M:0]: RAM read control for M access ports (rst = 0)
- mem_wr_en\[M:0]: RAM write control for M access ports (rst = 0)