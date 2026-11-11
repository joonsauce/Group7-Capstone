## 7. Buffer Controller

The buffer controller is the only module that writes to the output buffer. While the FSM runs the model's last layer, the buffer controller takes the results from the cache controllers as they are computed, one per systolic array core, in a fixed order, and writes them into the output buffer. The output buffer is a FIFO, so the results come out in the order they were written, and object detection reads it whenever it is not empty. The buffer controller does not read the output buffer.

### 7.1 Definitions

| Term | Definition |
|---|---|
| FIFO | First-in first-out memory: entries are read out in the same order they were written |
| Output buffer | A FIFO of RES_W-bit entries, written by the buffer controller and read by object detection |
| Round pointer | Internal register selecting the cache controller whose result is accepted next, from 0 to N_CORES − 1 |
| Selected core | The cache controller whose number equals the round pointer |

N_CORES, RES_W, result and output tensor are defined in sections 1 and 2.

### 7.2 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Pipeline control FSM (stage_rst) | Asynchronous active-high reset |
| comp_last | in | 1 | Pipeline control FSM | The model's last layer is being run |
| core_data | in | N_CORES × 64 | Cache controllers | One result from each cache controller: bits [64i + 63 : 64i] are cache controller i's result |
| core_valid | in | N_CORES | Cache controllers | Bit i is HI when cache controller i has a last-layer result to send |
| core_ready | out | N_CORES | Cache controllers | Bit i is HI when the buffer controller accepts cache controller i's result on this clk edge |
| buf_full | in | 1 | Output buffer | The output buffer cannot accept another entry |
| wr_en | out | 1 | Output buffer | Write enable |
| wr_data | out | 64 | Output buffer | Data to write |

### 7.3 Requirements

| ID | Requirement |
|---|---|
| BUF-01 | When comp_last goes HI, the round pointer shall be set to 0. |
| BUF-02 | core_ready[i] shall be HI when comp_last is HI, buf_full is LO, and i equals the round pointer; core_ready[i] shall be LO otherwise. |
| BUF-03 | At most one bit of core_ready shall be HI at any time. |
| BUF-04 | When comp_last is HI, buf_full is LO, and core_valid of the selected core is HI, wr_en shall be HI and wr_data shall equal core_data of the selected core. |
| BUF-05 | wr_en shall be LO when the conditions of BUF-04 are not met. |
| BUF-06 | On each clk rising edge where wr_en is HI, the round pointer shall advance to the next cache controller, wrapping from N_CORES − 1 to 0. |
| BUF-07 | While rst is HI, the round pointer shall be 0, and core_ready, wr_en and wr_data shall be 0. |