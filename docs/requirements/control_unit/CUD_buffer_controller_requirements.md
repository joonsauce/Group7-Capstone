## 8. Buffer Controller

The buffer controller is the only module that writes to the output buffer. It accepts results from the MAC output coordinator, writes them into the output buffer, tells the FSM when the buffer is nearly full, and, after each inference run, streams the run's results to the object detection box decoder.

### 8.1 Definitions

| Term | Definition |
|---|---|
| Output buffer | A RAM with 2^B entries of 8 bits, one write port and one read port, used as a circular buffer |
| Write pointer | Address of the next entry to be written |
| Read pointer | Address of the next entry to be read |
| Free entries | 2^B minus the number of entries written and not yet read |

### 8.2 Parameters

B (output buffer address width) and MARGIN are defined in section 2. The output buffer read latency is 1 clk_sys cycle.

### 8.3 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_sys | in | 1 | FPGA oscillator | System clock |
| rst | in | 1 | Pipeline control FSM (stage_rst) | Asynchronous reset |
| res_data | in | 8 | MAC output coordinator | Result to write |
| res_valid | in | 1 | MAC output coordinator | res_data holds a result to transfer |
| res_ready | out | 1 | MAC output coordinator | The buffer controller can accept a result |
| done | in | 1 | Pipeline control FSM | Inference run complete; start streaming its results |
| full | out | 1 | Pipeline control FSM (buf_full) | Free entries are at or below MARGIN |
| wr_en | out | 1 | Output buffer | Write enable |
| wr_addr | out | B | Output buffer | Write address |
| wr_data | out | 8 | Output buffer | Data to write |
| rd_en | out | 1 | Output buffer | Read enable |
| rd_addr | out | B | Output buffer | Read address |
| rd_data | in | 8 | Output buffer | Data read from rd_addr |
| tns_data | out | 8 | Box decoder | One result of the output tensor |
| tns_req | out | 1 | Box decoder | tns_data holds a result to transfer |
| tns_last | out | 1 | Box decoder | tns_data is the last result of the run |
| tns_ack | in | 1 | Box decoder | The box decoder accepts tns_data |

### 8.4 Write Requirements

| ID | Requirement |
|---|---|
| BUF-01 | A result shall be accepted on a clk_sys rising edge when res_valid and res_ready are both HI. |
| BUF-02 | res_ready shall be HI only when free entries is greater than 0. |
| BUF-03 | When a result is accepted, wr_en shall be HI for that clk_sys cycle, wr_data shall equal res_data and wr_addr shall equal the write pointer. |
| BUF-04 | The write pointer shall increase by 1 after each accepted result, wrapping from 2^B − 1 to 0. |
| BUF-05 | wr_en shall not be HI when free entries is 0. |
| BUF-06 | full shall be HI when free entries is less than or equal to MARGIN, and LO otherwise. |
| BUF-07 | MARGIN shall be at least the number of results that can still arrive after full goes HI. |

### 8.5 Read Requirements

| ID | Requirement |
|---|---|
| BUF-08 | When done is HI, the buffer controller shall stream every result written during the completed run to the box decoder, oldest first. |
| BUF-09 | A result shall be transferred to the box decoder on a clk_sys rising edge when tns_req and tns_ack are both HI. |
| BUF-10 | While tns_req is HI and tns_ack is LO, tns_data, tns_req and tns_last shall not change. |
| BUF-11 | tns_last shall be HI with the final result of the run and LO otherwise. |
| BUF-12 | The read pointer shall increase by 1 after each result transferred to the box decoder, wrapping from 2^B − 1 to 0. |

### 8.6 Reset Requirements

| ID | Requirement |
|---|---|
| BUF-13 | While rst is HI, res_ready, full, wr_en, wr_addr, wr_data, rd_en, rd_addr, tns_data, tns_req and tns_last shall be 0, and the write and read pointers shall be 0. |