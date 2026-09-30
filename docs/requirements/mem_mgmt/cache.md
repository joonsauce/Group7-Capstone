# Cache Requirements

## Input Pins
- clk: cache access clk (maximum x Hz frequency)
- rst: rising-edge triggered reset
- req\[N:0]: requests from N compute units
- data_in\[W:0]: input data to write to cache, W bits wide
- wr_en: enable write mode of the cache
- rd_en: enable read mode of the cache
- addr\[C:0]: cache access index, C bits wide

## Output Pins
- ack \[N:0]: acknowledges to N compute units (rst = 0)
- data_out\[W:0]: output data from cache, W bits wide (rst = 0)
- full: indicates there are no more available space in the cache (rst = 0)

## Details
- When wr_en is asserted and full is LOW, the cache shall accept data store request.
- The next write address shall be incremented once a write is complete. 
- If wr_en and rd_en is HI at the same clock cycle, the cache shall operate in read mode.