## 8. Buffer Controller

### 8.1 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_sys | in | 1 | Clock source | Chip clock |
| rst | in | 1 | FSM (stage_rst) | Reset |
| res_data | in | W | MAC output coordinator | Result to write |
| res_valid | in | 1 | MAC output coordinator | res_data is valid |
| buf_free | in | B+1 | Output buffer | Number of free entries |
| buf_wr_en | out | 1 | Output buffer | Write enable |
| buf_addr | out | B | Output buffer | Write address |
| buf_data | out | W | Output buffer | Data to write |
| buf_full | out | 1 | FSM | Output buffer full |

### 8.2 Requirements

| ID | Requirement |
|---|---|
| BUF-01 | When res_valid is asserted and buf_full is deasserted, res_data shall be written to the output buffer on that clk_sys edge. |
| BUF-02 | buf_addr shall increment by 1 after each completed write and wrap to 0 after the last address. |
| BUF-03 | buf_full shall assert when buf_free is less than or equal to MARGIN. |
| BUF-04 | MARGIN shall be at least the number of results that can still arrive after buf_full asserts. |
| BUF-05 | buf_wr_en shall not assert when the output buffer has no free entries. |
| BUF-06 | No result shall be overwritten or lost while the pipeline is stalled. |
| BUF-07 | When rst is asserted, buf_wr_en, buf_addr, buf_data and buf_full shall be 0. |
