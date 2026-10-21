# Cache Requirements

## Input Pins
- clk: cache access clk (maximum x Hz frequency). Comes from clock source.
- rst: rising-edge triggered reset. Comes from control FSM.
- data_in\[W-1:0]: input data to write to cache, W bits wide. 
- wr_en: enable write mode of the cache. Comes from cache controller.
- rd_en: enable read mode of the cache. Comes from cache controller.
- addr\[C-1:0]: cache access index, C bits wide. Comes from cache controller.

## Output Pins
- data_out\[W-1:0]: output data from cache, W bits wide. Connects to cache controller.

## Resource Requirement
- Flops: W*C
- LUTs: ceil(log2(C)/2) (assume 4-input LUT)

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, data_out shall be 0.
- When rst asserts, all internal flops shall be 0.

## Read Behavior
- When rd_en is asserted, the requested data shall be read from the requested address in 1 clock cycle.

## Write Behavior
- When wr_en is asserted, the requested data shall be written to the requested address in 2 clock cycles.

## Mission-mode Behavior
- When wr_en and rd_en is asserted at the same clk edge, the cache shall operate in read mode.