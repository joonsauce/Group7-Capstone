## 7. MAC Output Coordinator

### 7.1 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_sys | in | 1 | Clock source | Chip clock |
| rst | in | 1 | FSM (stage_rst) | Reset |
| mac_data | in | N × W | MAC array | Results from each MAC column |
| mac_col_valid | in | N | MAC array | Result ready, per column |
| stall | in | 1 | FSM | Pause output |
| res_data | out | W | Buffer controller | Current result |
| res_valid | out | 1 | Buffer controller | res_data is valid |
| mac_ack | out | 1 | FSM | All column results for this request passed on |

### 7.2 Requirements

| ID | Requirement |
|---|---|
| MAC-01 | Results shall be passed on in column order, from column 0 to column N−1. |
| MAC-02 | Every result flagged by mac_col_valid shall be passed on exactly once. |
| MAC-03 | res_valid shall be asserted for exactly 1 cycle per result while stall is deasserted (so the buffer writes each result exactly once, with no duplicates or missed results). |
| MAC-04 | When stall is asserted, res_data and res_valid shall hold their current values. |
| MAC-05 | mac_ack shall assert only after all N column results for the current request have been passed on. |
| MAC-06 | When rst is asserted, res_data, res_valid and mac_ack should be 0. |
