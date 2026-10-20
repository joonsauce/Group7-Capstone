# Cache Controller Requirements

## Input Pins
- clk: cache access clk (maximum x Hz frequency). Comes from clock source.
- rst: rising-edge triggered reset. Comes from control FSM.
- rd_en: enable read mode of the cache. Comes from MAC unit.
- addr\[C-1:0]: cache access index, C bits wide. Comes from MAC unit.
- mem_ack: RAM data ready signal. Comes from RAM controller.
- mem_data_in\[W-1:0]: model weight to write to cache, W bits wide. Comes from RAM controller.
- mac_data_in\[W-1:0]: computed value to write to cache, W bits wide. Comes from MAC unit.

## Output Pins
- mem_req: request access to RAM. Connects to RAM controller.
- mem_addr\[M-1:0]: RAM address, M bits wide. Connects to RAM controller.
- wr_en: enable write mode of the cache. Connects to the cache unit.
- data_out\[W-1:0]: output data from cache, W bits wide. Connects to output buffer.

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, data_out shall be 0.
- When rst asserts, wr_en shall be 0.
- When rst asserts, mem_req shall be 0.
- When rst asserts, mem_addr shall be 0.