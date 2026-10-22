# Cache Controller Requirements

## Input Pins
- clk: cache access clk (maximum x Hz frequency). Comes from clock source.
- rst: rising-edge triggered reset. Comes from control FSM.
- mac_req: request for data from cache. Comes from MAC unit.
- addr_in\[C-1:0]: cache access index, C bits wide. Comes from MAC unit.
- mem_ack: indicates data ready from RAM. Comes from RAM controller.
- cache_data_in\[W-1:0]: data from cache, W bits wide. Comes from cache unit.
- mem_data_in\[W-1:0]: model weight to write to cache, W bits wide. Comes from RAM controller.
- mac_data_in\[W-1:0]: computed value to write to cache, W bits wide. Comes from MAC unit.

## Output Pins
- mem_req: request access to RAM. Connects to RAM controller.
- mem_addr\[M-1:0]: RAM address, M bits wide. Connects to RAM controller.
- rd_en: enable read mode of the cache. Connects to the cache unit.
- wr_en: enable write mode of the cache. Connects to the cache unit.
- mac_ack: indicate data ready from cache. Connects to MAC unit.
- addr_out\[C-1:0]: cache access index, C bits wide. Connects to the cache unit.
- data_out\[W-1:0]: output data from cache, W bits wide. Connects to MAC unit and output buffer.

## Internal Registers
- data_valid\[C-1:0]: tracks validity of data at each index.
- mac_req_d: delayed req for cache ready syncing.

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, data_out shall be 0.
- When rst asserts, wr_en shall be 0.
- When rst asserts, mem_req shall be 0.
- When rst asserts, mem_addr shall be 0.
- When rst asserts, data_valid shall be 0. 

## Cache organization
- Least significant cache address index must contain the values from the least significant row/column.

## Cache write address algorithm
- When wr_en asserts, addr_out shall only be set to a value of Y if and only if data_valid\[Y] is 0.
- On the next clock cycle after wr_en asserts, data_valid\[addr_out] shall be set to 1.

## Mission-mode Behavior
- When mac_req is 0, addr_out shall be 0. 
- When mac_req asserts, addr_out shall equal addr_in on the next posedge of clk.
- When mac_req asserts, data_valid\[addr_out] shall be set to 0.
- When mac_req asserts, rd_en shall assert for one clock cycle.
- When mac_req asserts, mac_req_d shall be set to 1 for one clock cycle.
- When mac_req_d is 1 at posedge of clk, mac_ack shall assert for one clock cycle.
- When mac_req_d is 1 at posedge of clk, data_out shall be set to cache_data_in.
- When mem_ack asserts, wr_en shall assert at the next posedge of clk.
