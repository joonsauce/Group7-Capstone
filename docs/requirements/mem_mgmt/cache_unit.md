# Cache Requirements

## Input Pins
- clk: cache access clk (maximum x Hz frequency)
- rst: rising-edge triggered reset
- req: request from compute unit
- data_in\[W:0]: input data to write to cache, W bits wide
- wr_en: enable write mode of the cache
- rd_en: enable read mode of the cache
- addr\[C:0]: cache access index, C bits wide

## Output Pins
- ack: acknowledge to compute unit (rst = 0)
- data_out\[W:0]: output data from cache, W bits wide (rst = 0)

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, ack shall be 0.
- When rst asserts, data_out shall be 0.

## Details
- The next write address shall be incremented once a write is complete. 
- When wr_en and rd_en is HI at the same clk edge, the rd_en shall take precedence.