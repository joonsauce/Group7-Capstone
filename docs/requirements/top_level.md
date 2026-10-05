# Top-level Architectural Requirements

## Technical Modules
- [I/O Image Processing]()
- [Memory Management](/docs/requirements/mem_mgmt/mem_mgmt.md)
- [Digital Logic Optimization]()
- [Digital Logic Control]()
- [Object Detection/Classification]()

## Diagram
![NIHAO Top Level Diagram](/docs/requirements/nihao_top_level.png "NIHAO Top Level Diagram")

## Reset behaviors
- The device shall use a rising-edge sensitive reset
- When rst is asserted, mem_rd_en shall read 0
- When rst is asserted, mem_wr_en shall read 0
- When rst is asserted, mem_wr_data shall read 0
- When rst is asserted, display_out shall read 0

## Clock requirements
- The clock shall have a maximum duty cycle of 50%
- The clk input must accept a minimum frequency of x MHz
- The clk input must not exceed a frequency of x MHz

## Display Output requirements
- The display output must conform to x specification
- The display output resolution must be j x k 

## Resource requirements
- The ASIC design must use less than x LUTs
- The ASIC design must use less than x flops