## 7. MAC Output Coordinator

The MAC output coordinator collects MAC results from the cache controllers, one cache controller per MAC array column, and passes them to the buffer controller one at a time in column order. The buffer controller is the only module that writes to the output buffer; the cache controllers send results to the coordinator instead of to the output buffer. The coordinator tells the FSM when all results for one MAC request have been passed on.

### 7.1 Definitions

| Term | Definition |
|---|---|
| Valid/ready handshake | A data transfer happens on a clk_sys rising edge when the sender's valid and the receiver's ready are both HI |
| Column | One cache controller and the MAC array column it serves, numbered 0 to N−1 |
| Round | One result transferred from each column, in order from column 0 to column N−1 |

### 7.2 Parameters

| Name | Description | Value |
|---|---|---|
| N | Number of MAC array columns, equal to the number of cache controllers | TBD |
| R_REQ | Number of results produced for one MAC request | TBD |

Results are INT8 (8 bits), the output buffer word width agreed for the team.

### 7.3 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_sys | in | 1 | FPGA oscillator | System clock |
| rst | in | 1 | Pipeline control FSM (stage_rst) | Asynchronous reset |
| mac_req | in | 1 | Pipeline control FSM | A MAC request is in progress |
| mac_ack | out | 1 | Pipeline control FSM | All R_REQ results for this request have been passed on |
| col_data | in | N × 8 | Cache controllers | One result from each column, 8 bits per column |
| col_valid | in | N | Cache controllers | Bit i is HI when column i has a result to transfer |
| col_ready | out | N | Cache controllers | Bit i is HI when the coordinator accepts column i's result |
| res_data | out | 8 | Buffer controller | One result |
| res_valid | out | 1 | Buffer controller | res_data holds a result to transfer |
| res_ready | in | 1 | Buffer controller | The buffer controller can accept a result |

### 7.4 Requirements

| ID | Requirement |
|---|---|
| MAC-01 | A result from column i shall be accepted on a clk_sys rising edge when col_valid[i] and col_ready[i] are both HI. |
| MAC-02 | A result shall be transferred to the buffer controller on a clk_sys rising edge when res_valid and res_ready are both HI. |
| MAC-03 | Results shall be accepted in rounds, from column 0 to column N−1. |
| MAC-04 | At most one bit of col_ready shall be HI in any clk_sys cycle, and it shall be the bit of the next column in the current round. |
| MAC-05 | Each accepted result shall be transferred to the buffer controller exactly once, in the order it was accepted. |
| MAC-06 | While res_valid is HI and res_ready is LO, res_data and res_valid shall not change, and all bits of col_ready shall be LO. |
| MAC-07 | R_REQ shall be a multiple of N. |
| MAC-08 | When mac_req is HI and R_REQ results have been transferred for the current request, mac_ack shall be HI for 1 clk_sys cycle. |
| MAC-09 | The R_REQ result count and the round shall restart from column 0 on the clk_sys edge where mac_req and mac_ack are both HI. |
| MAC-10 | While rst is HI, res_data, res_valid, col_ready and mac_ack shall be 0. |