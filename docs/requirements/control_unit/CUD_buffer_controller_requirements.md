## 7. Buffer Controller

The buffer controller is the only module that writes to the output buffer. When the FSM carries out an OUTPUT instruction, the buffer controller takes the last layer's results from the cache controllers, one per systolic array core, in a fixed order, and writes each result at its index in the output tensor. Object detection reads the output buffer directly; the buffer controller does not read it.

### 7.1 Definitions

| Term | Definition |
|---|---|
| Output buffer | A RAM with 2^B entries of RES_W bits, written by the buffer controller and read by object detection |
| Write index | Internal counter holding the index in the output tensor of the next result to write, which is also its output buffer address |
| Round pointer | Internal register selecting the cache controller whose result is accepted next, from 0 to N_CORES − 1 |

N_CORES, RES_W, B, TNS_LEN, result and output tensor are defined in sections 1 and 2.

### 7.2 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Pipeline control FSM (stage_rst) | Asynchronous active-high reset |
| out_req | in | 1 | Pipeline control FSM | Write the output tensor to the output buffer |
| out_ack | out | 1 | Pipeline control FSM | The output tensor has been written |
| core_data | in | N_CORES × 64 | Cache controllers | One result from each cache controller: bits [64i + 63 : 64i] are cache controller i's result |
| core_valid | in | N_CORES | Cache controllers | Bit i is HI when cache controller i has a result to send |
| core_ready | out | N_CORES | Cache controllers | Bit i is HI when the buffer controller accepts cache controller i's result on this clk edge |
| wr_en | out | 1 | Output buffer | Write enable |
| wr_addr | out | B | Output buffer | Write address |
| wr_data | out | 64 | Output buffer | Data to write |
| buf_done | out | 1 | Object detection | The output buffer holds the complete output tensor of the current frame |

### 7.3 Requirements

| ID | Requirement |
|---|---|
| BUF-01 | 2^B shall be at least TNS_LEN. |
| BUF-02 | When out_req goes HI, the write index and the round pointer shall be set to 0. |
| BUF-03 | core_ready[i] shall be HI when out_req is HI, i equals the round pointer, and the write index is less than TNS_LEN; core_ready[i] shall be LO otherwise. |
| BUF-04 | When core_valid[i] and core_ready[i] are both HI, wr_en shall be HI, wr_addr shall equal the write index, and wr_data shall equal core_data[i]. |
| BUF-05 | wr_en shall be LO when there is no i for which core_valid[i] and core_ready[i] are both HI. |
| BUF-06 | On each clk rising edge where wr_en is HI, the write index shall increase by 1 and the round pointer shall advance to the next cache controller, wrapping from N_CORES − 1 to 0. |
| BUF-07 | out_ack shall be HI when out_req is HI and the write index equals TNS_LEN, and LO otherwise. |
| BUF-08 | buf_done shall be HI while the write index equals TNS_LEN, and LO otherwise. |
| BUF-09 | While rst is HI, the write index and the round pointer shall be 0, and core_ready, wr_en, wr_addr, wr_data, out_ack and buf_done shall be 0. |