## 6. Pipeline Control FSM

### 6.1 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_sys | in | 1 | Clock source | Chip clock |
| rst | in | 1 | Reset source | Asynchronous reset |
| start | in | 1 | Host | Begin an inference run |
| in_valid | in | 1 | Input synchronizer | Input data available |
| in_rd | out | 1 | Input synchronizer | FSM reads one entry from the FIFO |
| mem_req | out | 1 | Memory | Request memory stage |
| mem_ack | in | 1 | Memory | Memory stage complete |
| quant_en | out | 1 | Quantization | Enable quantization |
| mac_req | out | 1 | MAC array | Request MAC stage |
| mac_ack | in | 1 | MAC output coordinator | All valid MAC results for this request passed on |
| buf_full | in | 1 | Buffer controller | Output buffer full |
| stall | out | 1 | All stages | Pause pipeline |
| stage_rst | out | 1 | All stages | Reset to pipeline stages |
| done | out | 1 | Host | Inference run complete |
| err | out | 1 | Host | Ack timeout occurred |

### 6.2 States

| State | Description |
|---|---|
| IDLE | Waiting for start |
| LOAD | Memory stage requested; waiting for mem_ack |
| QUANT | Waiting Q_LAT cycles for quantization to finish |
| COMPUTE | MAC stage requested; waiting for mac_ack |
| STALL | Output buffer full; no new requests issued |
| DONE | Run complete; done asserted |
| ERROR | Ack timeout; err asserted |

### 6.3 Handshake Requirements

These apply to every req/ack pair (mem_req/mem_ack, mac_req/mac_ack).

| ID | Requirement |
|---|---|
| HS-01 | Only the FSM shall assert a req signal. |
| HS-02 | Once asserted, a req shall stay asserted until its matching ack is asserted. |
| HS-03 | The FSM shall deassert a req on the first clk_sys edge after its matching ack is asserted. (To avoid repeats) |
| HS-04 | A stage shall deassert its ack on the first clk_sys edge after its req is deasserted. |
| HS-05 | The FSM shall not assert a new req to a stage until that stage's ack is deasserted. |
| HS-06 | Data passed with a request shall remain stable while the req is asserted. (the stage may take several cycles to respond, so the data must not change until the request is acknowledged). |

### 6.4 FSM Requirements

| ID | Requirement |
|---|---|
| FSM-01 | When rst is asserted, the FSM shall enter IDLE and stage_rst shall be 1(send a reset for each individual stage). |
| FSM-02 | stage_rst shall deassert on the first clk_sys edge after the synchronized reset deasserts (all stages are released from reset one clock edge which is the fastest safe option after the FSM’s own reset ends). |
| FSM-03 | The FSM shall leave IDLE only when start is asserted. |
| FSM-04 | The FSM shall issue mem_req only when in_valid is asserted. (FSM should only start the memory stage if FIFO has data ready) |
| FSM-05 | quant_en shall assert on the cycle after mem_ack is asserted and remain asserted for Q_LAT cycles (as soon as memory finishes, the FSM activates quantization on and leaves it on for as long as quant takes). |
| FSM-06 | The FSM shall not issue mac_req until Q_LAT cycles after mem_ack is asserted. |
| FSM-07 | When buf_full is asserted, the FSM shall assert stall on the next clk_sys edge and issue no new requests. |
| FSM-08 | When buf_full deasserts, the FSM shall deassert stall and resume from the state it stalled in. |
| FSM-09 | If an ack is not received within T_OUT cycles of its req, the FSM shall enter ERROR and assert err. |
| FSM-10 | The FSM shall leave ERROR only on rst. |
| FSM-11 | done shall assert for 1 cycle when the final result of a run has been written to the output buffer. |
