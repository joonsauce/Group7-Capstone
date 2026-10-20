# RAM Access Arbiter Requirements

## Input Pins
- clk: memory access clk (maximum x Hz frequency)
- rst: rising-edge triggered reset
- req\[N-1:0]: requests from N cache controllers
- mem_addr_in\[N-1:0]\[W-1:0]: RAM address request from N compute units, W bits wide
- mem_data_in\[M-1:0]\[W-1:0]: RAM data from M access ports
- rd_en\[N-1:0]: read enables from N compute units
- wr_en: write enables from the input interface

## Output Pins
- ack \[N-1:0]: acknowledges to N cache controllers (rst = 0)
- data\[N-1:0]\[W-1:0]: data connected to N cache controllers, W bits wide (rst = 0)
- mem_addr_out\[M-1:0][W-1:0]: RAM address for M access ports, W bits wide (rst = 0)
- mem_rd_en\[M-1:0]: RAM read control for M access ports (rst = 0)
- mem_wr_en\[M-1:0]: RAM write control for M access ports (rst = 0)

## Internal Registers
- prev \[ceil(log2(N))-1:0]: pointer for previously granted cache unit index

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, ack shall read 0.
- When rst asserts, data shall read 0.
- When rst asserts, mem_addr_out shall read 0.
- When rst asserts, mem_rd_en shall read 0.
- When rst asserts, mem_wr_en shall read 0.
- When rst asserts, prev shall be 0. 

## Round-Robin Algorithm
- The module shall have a parameter N indicating the number of units that can access the RAM.
- The prev register shall keep track of the previous granted unit's index.
- At each posedge of clk, the first req index after prev shall be given read access to the RAM.
- At any given posedge of clk, only one ack shall assert.
- When ack asserts, prev shall be set to the index of the unit with the grant.
- When req\[i] is 0, data\[i] shall be 0 for all i in range \[0, N-1].
- When the RAM data is ready, the associated ack shall be asserted for 1 clock cycle. 
- When the ack asserts, the associated data shall be the RAM data that was read. 

## Mission-mode Behavior
- At each posedge of clk, changes to the req shall be detected.
