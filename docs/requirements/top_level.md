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