# RAM Access Arbiter Requirements

## Input Pins
- clk: memory access clk (maximum x Hz frequency)
- rst: rising-edge triggered reset
- req\[N:0]: requests from N compute units
- mem_addr_in\[N:0][W:0]: RAM address request from N compute units, W bits wide
- rd_en\[N:0]: read enables from N compute units
- wr_en: write enables from the input interface

## Output Pins
- ack \[N:0]: acknowledges to N compute units (rst = 0)
- data\[W:0]: current data to be read (rst = 0)
- mem_addr_out\[M:0][W:0]: RAM address for M access ports, W bits wide (rst = 0)
- mem_rd_en\[M:0]: RAM read control for M access ports (rst = 0)
- mem_wr_en\[M:0]: RAM write control for M access ports (rst = 0)

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, ack shall read 0 at the next clock cycle.
- When rst asserts, data shall read 0 at the next clock cycle.
- When rst asserts, mem_addr_out shall read 0 at the next clock cycle.
- When rst asserts, mem_rd_en shall read 0 at the next clock cycle.
- When rst asserts, mem_wr_en shall read 0 at the next clock cycle.