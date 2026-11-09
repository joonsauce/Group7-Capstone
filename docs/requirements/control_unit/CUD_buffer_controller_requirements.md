## 7. Buffer Controller

The buffer controller is the only module that writes to the output buffer. While the FSM runs the model's last layer, the buffer controller takes the results from the cache controllers as they are computed, one per systolic array core, in a fixed order, and writes each result at its index in the output tensor. Object detection reads the output buffer directly and can read each entry as soon as it is written; the buffer controller does not read it.

### 7.1 Definitions

| Term | Definition |
|---|---|
| Output buffer | A RAM with 2^B entries of RES_W bits, written by the buffer controller and read by object detection |
| Write index | Internal counter holding the index in the output tensor of the next result to write, which is also its output buffer address |
| Round pointer | Internal register selecting the cache controller whose result is accepted next, from 0 to N_CORES − 1 |
| Selected core | The cache controller whose number equals the round pointer |

N_CORES, RES_W, B, TNS_LEN, result and output tensor are defined in sections 1 and 2.

### 7.2 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Pipeline control FSM (stage_rst) | Asynchronous active-high reset |
| comp_last | in | 1 | Pipeline control FSM | The model's last layer is being computed |
| core_data | in | N_CORES × 64 | Cache controllers | One result from each cache controller: bits [64i + 63 : 64i] are cache controller i's result |
| core_valid | in | N_CORES | Cache controllers | Bit i is HI when cache controller i has a last-layer result to send |
| core_ready | out | N_CORES | Cache controllers | Bit i is HI when the buffer controller accepts cache controller i's result on this clk edge |
| wr_en | out | 1 | Output buffer | Write enable |
| wr_addr | out | B | Output buffer | Write address |
| wr_data | out | 64 | Output buffer | Data to write |
| buf_count | out | B + 1 | Object detection | Number of output tensor entries written so far in the current frame |
| buf_done | out | 1 | Object detection | The output buffer holds the complete output tensor of the current frame |

### 7.3 Requirements

| ID | Requirement |
|---|---|
| BUF-01 | 2^B shall be at least TNS_LEN. |
| BUF-02 | When comp_last goes HI, the write index and the round pointer shall be set to 0. |
| BUF-03 | core_ready[i] shall be HI when comp_last is HI, i equals the round pointer, and the write index is less than TNS_LEN; core_ready[i] shall be LO otherwise. |
| BUF-04 | At most one bit of core_ready shall be HI at any time. |
| BUF-05 | When comp_last is HI, the write index is less than TNS_LEN, and core_valid of the selected core is HI, wr_en shall be HI, wr_addr shall equal the write index, and wr_data shall equal core_data of the selected core. |
| BUF-06 | wr_en shall be LO when the conditions of BUF-05 are not met. |
| BUF-07 | On each clk rising edge where wr_en is HI, the write index shall increase by 1 and the round pointer shall advance to the next cache controller, wrapping from N_CORES − 1 to 0. |
| BUF-08 | buf_count shall equal the write index. |
| BUF-09 | buf_done shall be HI while the write index equals TNS_LEN, and LO otherwise. |
| BUF-10 | While rst is HI, the write index and the round pointer shall be 0, and core_ready, wr_en, wr_addr, wr_data, buf_count and buf_done shall be 0. |