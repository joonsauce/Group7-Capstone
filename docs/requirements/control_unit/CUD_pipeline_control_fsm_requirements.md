## 6. Pipeline Control FSM

### 6.1 Layer Settings

Layers, the layer table and the parameters N_LAYERS, L_W and R_W are defined in section 9 (QTU Instructions).

### 6.2 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_sys | in | 1 | FPGA oscillator | System clock |
| rst | in | 1 | Reset source | Asynchronous reset |
| start | in | 1 | Host | Begin an inference run |
| pwr_dn | in | 1 | Host | Request power-down |
| in_valid | in | 1 | I/O input FIFO | Input FIFO holds at least one entry |
| in_rd | out | 1 | I/O input FIFO | FSM reads one entry from the input FIFO |
| init_req | out | 1 | Memory | Request model weights be loaded into RAM |
| init_ack | in | 1 | Memory | Model weights loaded |
| cfg_done | in | 1 | Config loader | Configuration image fully loaded |
| mem_req | out | 1 | Memory | Request memory stage |
| mem_ack | in | 1 | Memory | Memory stage complete |
| quant_en | out | 1 | Quantization (QTU) | Enable quantization |
| layer_idx | out | L_W | Memory, QTU instructions | Index of the current layer |
| layer_reqs | in | R_W | QTU instructions | MAC request count for the current layer |
| last_layer | in | 1 | QTU instructions | Current layer is the last layer of the model |
| mac_req | out | 1 | MAC array, MAC output coordinator | Request MAC stage |
| mac_ack | in | 1 | MAC output coordinator | All MAC results for this request passed on |
| buf_full | in | 1 | Buffer controller (full) | Output buffer nearly full |
| stall | out | 1 | All stages | Pause pipeline |
| stage_rst | out | 1 | All stages | Reset to pipeline stages |
| done | out | 1 | Buffer controller | Inference run complete |
| err | out | 1 | Host | Ack timeout occurred |

### 6.3 States

| State | Description |
|---|---|
| STARTUP | Model weights are loaded into RAM and the configuration image is loaded, after reset or power-up |
| IDLE | Waiting for start and input data |
| LOAD | Memory stage requested; waiting for mem_ack |
| QUANT | Quantization enabled for Q_LAT cycles |
| COMPUTE | MAC stage requested; waiting for mac_ack; next memory load may be requested |
| STALL | Output buffer full; pipeline paused |
| DONE | Inference run complete |
| ERROR | A stage did not acknowledge within T_OUT cycles; the FSM stops instead of waiting indefinitely and reports err |
| POWERDOWN | All stages held in reset; no requests issued |

### 6.4 Handshake Requirements

These apply to each req/ack pair: init_req/init_ack, mem_req/mem_ack and mac_req/mac_ack. All signals in a pair are on clk_sys, so a request completes in a single phase.

| ID | Requirement |
|---|---|
| HS-01 | Only the FSM shall assert init_req, mem_req and mac_req. |
| HS-02 | A request shall complete on a clk_sys rising edge when the req and its matching ack are both HI. |
| HS-03 | Once asserted, each req shall remain HI until its request completes. |
| HS-04 | After a request completes, its req shall go LO on the same clk_sys edge unless the FSM starts the next request on that edge. |
| HS-05 | Data sent with a req shall remain stable while that req is HI. |

### 6.5 FSM Requirements

**Reset and startup**

| ID | Requirement |
|---|---|
| FSM-01 | When rst asserts, the FSM shall enter STARTUP and stage_rst shall assert, without waiting for a clk_sys edge. |
| FSM-02 | When rst deasserts, stage_rst shall deassert on the next clk_sys rising edge. |
| FSM-03 | While the FSM is in STARTUP and stage_rst is deasserted, init_req shall assert. |
| FSM-04 | When the FSM is in STARTUP, init_ack has been received and cfg_done is HI, the FSM shall enter IDLE. |

**Layer tracking**

| ID | Requirement |
|---|---|
| FSM-05 | When the FSM leaves IDLE for LOAD, layer_idx shall be 0. |
| FSM-06 | layer_idx shall not change while quant_en is HI. |

**Inference run**

| ID | Requirement |
|---|---|
| FSM-07 | When the FSM is in IDLE and both start and in_valid are asserted, the FSM shall enter LOAD. |
| FSM-08 | When the FSM enters LOAD and mem_req is deasserted, in_rd shall assert for 1 clk_sys cycle and mem_req shall assert. |
| FSM-09 | When mem_ack is asserted while the FSM is in LOAD, the FSM shall enter QUANT. |
| FSM-10 | While the FSM is in QUANT, quant_en shall be asserted; after Q_LAT clk_sys cycles, the FSM shall enter COMPUTE, or STALL if buf_full is asserted. |
| FSM-11 | When the FSM enters COMPUTE, mac_req shall assert. |
| FSM-12 | While the FSM is in COMPUTE, if in_valid is asserted and mem_req is deasserted, in_rd shall assert for 1 clk_sys cycle and mem_req shall assert to load the next data. |
| FSM-13 | When mac_ack is asserted while the FSM is in COMPUTE and fewer than layer_reqs MAC requests of the current layer have completed, the FSM shall enter QUANT if mem_ack for the next load has been received, and LOAD otherwise. |
| FSM-14 | When mac_ack is asserted while the FSM is in COMPUTE for the last MAC request of the current layer and last_layer is LO, layer_idx shall increase by 1. |
| FSM-15 | When mac_ack is asserted while the FSM is in COMPUTE for the last MAC request of the current layer and last_layer is HI, the FSM shall enter DONE. |
| FSM-16 | When the FSM enters DONE, done shall assert for 1 clk_sys cycle and the FSM shall then enter IDLE. |

**Stall**

| ID | Requirement |
|---|---|
| FSM-17 | When buf_full asserts while the FSM is in LOAD or COMPUTE, the FSM shall enter STALL on the next clk_sys edge. |
| FSM-18 | While the FSM is in STALL, stall shall be asserted and no req shall newly assert. |
| FSM-19 | When buf_full deasserts while the FSM is in STALL, the FSM shall return to LOAD if it entered STALL from LOAD, and to COMPUTE otherwise. |

**Error**

| ID | Requirement |
|---|---|
| FSM-20 | When the FSM is in STARTUP, LOAD or COMPUTE and a req has been asserted for T_OUT clk_sys cycles without its matching ack asserting, the FSM shall enter ERROR. |
| FSM-21 | While the FSM is in STALL, the T_OUT cycle count shall pause. |
| FSM-22 | While the FSM is in ERROR, err shall be asserted and init_req, mem_req and mac_req shall be deasserted. |
| FSM-23 | The FSM shall leave ERROR only when rst asserts. |

**Power-down**

| ID | Requirement |
|---|---|
| FSM-24 | When pwr_dn asserts while the FSM is in IDLE, the FSM shall enter POWERDOWN. |
| FSM-25 | While the FSM is in POWERDOWN, stage_rst shall be asserted and init_req, mem_req and mac_req shall be deasserted. |
| FSM-26 | When pwr_dn deasserts while the FSM is in POWERDOWN, the FSM shall enter STARTUP. |