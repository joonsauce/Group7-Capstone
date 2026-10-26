# RAM Access Arbiter Requirements

## Input Pins
- clk: memory access clk (maximum x Hz frequency). Comes from clock source.
- rst: rising-edge triggered reset. Comes from control FSM.
- req\[N-1:0]: request for RAM read access. Comes from N cache controllers.
- mem_addr_in\[N-1:0]\[A-1:0]: requested RAM address, A bits wide. Comes from N cache controlleres. 
- mem_wr_data\[W-1:0]: model weights to be written to the RAM, W bits wide. Comes from input interface.
- mem_data_in\[M-1:0]\[W-1:0]: RAM data, W bits wide. Comes from M RAM access ports.
- wr_en: request to write to RAM. Comes from control FSM.

## Output Pins
- ack \[N-1:0]: indicate RAM data ready. Connects to N cache controllers.
- data\[N-1:0]\[W-1:0]: RAM data, W bits wide. Connects to N cache controllers. 
- mem_addr_out\[M-1:0][A-1:0]: RAM access address, A bits wide. Connects to M RAM access ports.
- mem_data_out\[M-1:0][W-1:0]: data to write to RAM, W bits wide. Connects to M RAM access ports.
- mem_rd_en\[M-1:0]: RAM read enable control. Connects to M RAM access ports.
- mem_wr_en\[M-1:0]: RAM write enable control. Connects to M RAM access ports. 

## Internal Registers
- arbt_prev \[ceil(log2(N))-1:0]: pointer for previously granted cache unit index
- mem_addr_int\[A-1:0]: internal counter for memory address writing

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, ack shall read 0.
- When rst asserts, data shall read 0.
- When rst asserts, mem_addr_out shall read 0.
- When rst asserts, mem_data_out shall read 0.
- When rst asserts, mem_rd_en shall read 0.
- When rst asserts, mem_wr_en shall read 0.
- When rst asserts, arbt_prev shall be 0. 
- When rst asserts, mem_addr_int shall be 0.

## Startup
- Model weights can only be loaded onto the RAM in the control FSM's STARTUP state.
- Instructions can only be loaded onto the RAM in the control FSM's STARTUP state.
- When wr_en is 1, mem_wr_en shall be equal to an inverted clk.
- When wr_en is 1, mem_rd_en shall be 0.
- When wr_en is 1, mem_data_out shall follow mem_data_in.
- When wr_en is 1, mem_addr_out shall follow mem_addr_int.
- When wr_en is 1, mem_addr_int shall increment by M at each posedge of clk.
- mem_wr_data must change every clk cycle.

## Round-Robin Algorithm
- The module shall have a parameter N indicating the number of units that can access the RAM.
- The arbt_prev register shall keep track of the previous granted unit's index.
- At each posedge of clk, the first req index after arbt_prev shall be given read access to the RAM.
- At any given posedge of clk, only one ack shall assert.
- When ack asserts, arbt_prev shall be set to the index of the unit with the grant.
- When req\[i] is 0, data\[i] shall be 0 for all i in range \[0, N-1].
- When the RAM data is ready, the associated ack shall be asserted for 1 clock cycle. 
- When the ack asserts, the associated data shall be the RAM data that was read. 

## Mission-mode Behavior
Mission mode is defined as a non-reset, non-startup state of the ASIC.
- At each posedge of clk, changes to the req shall be detected.
- mem_wr_en must be 0.
- mem_addr_int must retain its value.
- mem_data_out must be 0.
- When rd_en\[i] is 1, mem_addr_out\[X] shall follow mem_addr_in\[i].
- If mem_addr_in\[i] exceeds mem_addr_int, data\[i] shall read Z to indicate invalid address.