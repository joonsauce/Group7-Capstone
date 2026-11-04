## 7. MAC Output Coordinator

The MAC output coordinator collects the results of the model's last layer from the cache controllers, one cache controller per systolic array core, and passes them one at a time to the buffer controller. Results of other layers stay in the caches as inputs to the next layer and never reach the coordinator. Writing a result to the output buffer does not mean it leaves the device immediately; the buffer controller streams it to object detection when the box decoder accepts it.

### 7.1 Definitions

| Term | Definition |
|---|---|
| Round pointer | Internal register selecting the core whose result the coordinator accepts next, from 0 to N_CORES − 1 |
| Output register | Internal register holding one result until the buffer controller accepts it; it is either empty or full |

N_CORES and RES_W are defined in section 2.

### 7.2 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Pipeline control FSM (stage_rst) | Asynchronous active-high reset |
| core_data | in | N_CORES × 64 | Cache controllers | One result from each core's cache controller |
| core_valid | in | N_CORES | Cache controllers | Bit i is HI when core i's cache controller has a last-layer result to send |
| core_ready | out | N_CORES | Cache controllers | Bit i is HI when the coordinator will accept core i's result on the next clk rising edge |
| res_data | out | 64 (RES_W) | Buffer controller | The result in the output register |
| res_valid | out | 1 | Buffer controller | The output register holds a result |
| res_ready | in | 1 | Buffer controller | The buffer controller can accept a result |

### 7.3 Requirements

| ID | Requirement |
|---|---|
| MAC-01 | core_ready[i] shall be HI when i equals the round pointer and the output register is empty, and LO otherwise. |
| MAC-02 | When core_valid[i] and core_ready[i] are both HI on a clk rising edge, core_data[i] shall be stored in the output register, and the round pointer shall advance to the next core, wrapping from N_CORES − 1 to 0. |
| MAC-03 | res_valid shall be HI while the output register is full, and LO while it is empty. |
| MAC-04 | res_data shall equal the result stored in the output register. |
| MAC-05 | When res_valid and res_ready are both HI on a clk rising edge, the output register shall become empty. |
| MAC-06 | While rst is HI, the output register shall be empty, the round pointer shall be 0, and res_data, res_valid and core_ready shall be 0. |

### 7.4 Design Rationale

- **Only the last layer's results:** intermediate results are the next layer's inputs, so they stay in the caches. Only the final output tensor needs to go to the output buffer.
- **Round-robin over cores:** taking one result from each core in turn keeps the results in a fixed, predictable order that object detection can rely on.
- **Output register and valid/ready:** if the buffer controller cannot accept a result, the output register stays full, core_ready stays LO, and the cache controllers wait. Only this path pauses; the rest of the pipeline keeps running.
- **One writer to the output buffer:** results reach the output buffer only through this coordinator and the buffer controller, not through the cache controllers directly.