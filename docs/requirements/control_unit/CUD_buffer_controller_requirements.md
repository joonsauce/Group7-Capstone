## 8. Buffer Controller

The buffer controller is the only module that writes to the output buffer. It accepts results from the MAC output coordinator, writes them into the output buffer, and streams them to the object detection box decoder as soon as they are available, without waiting for the frame to finish.

### 8.1 Definitions

| Term | Definition |
|---|---|
| Output buffer | A RAM with 2^B entries of 64 bits (RES_W), one write port and one read port, used as a circular buffer |
| Write pointer | Address of the next entry to be written |
| Read pointer | Address of the next entry to be sent to the box decoder |
| Unread entries | The number of entries written and not yet sent to the box decoder |
| Free entries | 2^B minus the number of unread entries |
| Output tensor | The results of the model's last layer for one frame: TNS_LEN entries |
| Tensor count | Internal count of entries sent to the box decoder in the current output tensor |

B and RES_W are defined in section 2. The output buffer read latency is 1 clk cycle.

### 8.2 Parameters

| Name | Description | Value |
|---|---|---|
| TNS_LEN | Number of output buffer entries in one output tensor | Written through the configuration interface (section 3) |

### 8.3 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Pipeline control FSM (stage_rst) | Asynchronous active-high reset |
| res_data | in | 64 (RES_W) | MAC output coordinator | Result to write |
| res_valid | in | 1 | MAC output coordinator | res_data holds a result |
| res_ready | out | 1 | MAC output coordinator | The buffer controller can accept a result |
| cfg_wr | in | 1 | Configuration loader | Configuration write enable |
| cfg_addr | in | 12 | Configuration loader | Configuration address |
| cfg_data | in | 16 | Configuration loader | Configuration value |
| wr_en | out | 1 | Output buffer | Write enable |
| wr_addr | out | B | Output buffer | Write address |
| wr_data | out | 64 (RES_W) | Output buffer | Data to write |
| rd_en | out | 1 | Output buffer | Read enable |
| rd_addr | out | B | Output buffer | Read address |
| rd_data | in | 64 (RES_W) | Output buffer | Data read from rd_addr |
| tns_data | out | 64 (RES_W) | Box decoder | One entry of the output tensor |
| tns_req | out | 1 | Box decoder | tns_data holds an entry to send |
| tns_last | out | 1 | Box decoder | tns_data is the last entry of the output tensor |
| tns_ack | in | 1 | Box decoder | The box decoder accepts tns_data on this clk edge |

### 8.4 Write Requirements

| ID | Requirement |
|---|---|
| BUF-01 | res_ready shall be HI when free entries is greater than 0, and LO otherwise. |
| BUF-02 | When res_valid and res_ready are both HI on a clk rising edge, wr_en shall be HI for that cycle, wr_addr shall equal the write pointer, wr_data shall equal res_data, and the write pointer shall then increase by 1, wrapping from 2^B − 1 to 0. |
| BUF-03 | wr_en shall be LO on every other cycle. |

### 8.5 Read Requirements

| ID | Requirement |
|---|---|
| BUF-04 | rd_en and rd_addr shall be driven so that the entry at the read pointer is on rd_data whenever unread entries is greater than 0. |
| BUF-05 | tns_req shall be HI when unread entries is greater than 0 and the entry at the read pointer is on tns_data, and LO otherwise. |
| BUF-06 | tns_data shall equal the entry at the read pointer. |
| BUF-07 | tns_last shall be HI while tns_req is HI and the tensor count equals TNS_LEN − 1, and LO otherwise. |
| BUF-08 | When tns_req and tns_ack are both HI on a clk rising edge, the read pointer shall increase by 1, wrapping from 2^B − 1 to 0, and the tensor count shall increase by 1, or return to 0 if tns_last is HI. |
| BUF-09 | While tns_req is HI and tns_ack is LO, tns_data and tns_last shall not change. |

### 8.6 Configuration Requirements

| ID | Requirement |
|---|---|
| BUF-10 | When cfg_wr is HI on a clk rising edge and cfg_addr is CU_BASE + 1FE or CU_BASE + 1FF, cfg_data shall be written to the low or high 16 bits of TNS_LEN respectively; writes to other addresses shall be ignored. |

### 8.7 Reset Requirements

| ID | Requirement |
|---|---|
| BUF-11 | While rst is HI, res_ready, wr_en, wr_addr, wr_data, rd_en, rd_addr, tns_data, tns_req and tns_last shall be 0, and the write pointer, read pointer and tensor count shall be 0. TNS_LEN shall keep its value. |

### 8.8 Design Rationale

- **Stream as soon as possible:** entries are sent to the box decoder as soon as they are written, instead of after the frame ends. If the buffer waited for the whole frame, a tensor larger than the buffer would fill it, the pipeline could never finish, and nothing would be sent.
- **Why the tns ports:** there is no processor to read the output buffer, so the buffer controller hands the output tensor directly to the box decoder. tns_req and tns_ack form a valid/ready handshake, so the box decoder can pause the stream at any time without losing entries.
- **Why TNS_LEN and tns_last:** the box decoder processes one tensor per frame and needs to know where each tensor ends. TNS_LEN depends on the model, so it is loaded from the configuration image with the instructions.
- **64-bit tns_data:** each output buffer entry is one 64-bit systolic array result, so tns_data is 64 bits and each handshake sends one whole entry to the box decoder, with no splitting into smaller pieces.
- **Backpressure:** if the box decoder is slow, unread entries build up; when the buffer is full, res_ready goes LO and only the path from the caches waits.