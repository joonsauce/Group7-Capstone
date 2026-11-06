## 5. Synchronizers

The control unit provides two reusable synchronizer blocks for signals that cross from one clock domain to another. The signal synchronizer brings one single-bit signal into a destination clock domain. The reset synchronizer produces the reset for one clock domain. The control unit builds both blocks; the modules that need them place them, and the I/O image processing module integrates them where its signals cross clock domains.

### 5.1 Definitions

| Term | Definition |
|---|---|
| Synchronizer stage | One flip-flop in a series chain, clocked by clk_dst, that gives the previous flip-flop a full clk_dst cycle to settle |
| MTBF | Mean Time Between Failures: the average time between synchronizer failures, where a failure is the output showing a value that has not settled to 0 or 1 |
| ASYNC_REG | A Xilinx synthesis attribute placed on flip-flops to mark them as a synchronizer, so that Vivado places them next to each other and does not merge, duplicate or move them |
| Instantiating module | The module that places a synchronizer block in its design and connects its ports |
| Destination domain | The clock domain clocked by clk_dst |

### 5.2 Parameters

| Name | Description | Value |
|---|---|---|
| N_SYNC | Number of synchronizer stages | TBD, at least 2 |
| F_DST | Frequency of clk_dst | Set by the instantiating module |
| MTBF_MIN | Minimum acceptable synchronizer MTBF | TBD |

### 5.3 Signal Synchronizer Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_dst | in | 1 | Instantiating module | Destination clock: clk_sys, clk_pix or clk_disp |
| rst | in | 1 | Reset synchronizer of the destination domain (rst_dst) | Asynchronous active-high reset |
| sync_in | in | 1 | Instantiating module | Signal from another clock domain |
| sync_out | out | 1 | Instantiating module | sync_in synchronized to clk_dst |

### 5.4 Signal Synchronizer Requirements

| ID | Requirement |
|---|---|
| SYN-01 | sync_in shall pass through N_SYNC flip-flops in series, all clocked by clk_dst, before driving sync_out. |
| SYN-02 | N_SYNC shall be at least 2. |
| SYN-03 | N_SYNC shall be chosen so that the synchronizer MTBF is at least MTBF_MIN, accounting for F_DST, how often sync_in changes, and the flip-flop settling time given in the FPGA datasheet. |
| SYN-04 | The synchronizer flip-flops shall have the ASYNC_REG attribute. |
| SYN-05 | sync_in shall stay at each value for at least 2 clk_dst cycles before changing. |
| SYN-06 | A change on sync_in shall appear on sync_out within N_SYNC + 1 clk_dst cycles. |
| SYN-07 | While rst is HI, all signal synchronizer flip-flops and sync_out shall be 0. |

### 5.5 Reset Synchronizer Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_dst | in | 1 | Instantiating module | Clock of the destination domain |
| rst | in | 1 | Top-level reset | Asynchronous active-high reset |
| rst_dst | out | 1 | Flip-flops and signal synchronizers of the destination domain | Reset for the destination domain |

### 5.6 Reset Synchronizer Requirements

| ID | Requirement |
|---|---|
| RST-01 | Each clock domain that uses rst shall have exactly one reset synchronizer instance, and the flip-flops of that domain shall use its rst_dst as their reset. |
| RST-02 | When rst goes HI, rst_dst shall go HI without waiting for a clk_dst edge. |
| RST-03 | When rst goes LO, rst_dst shall go LO after N_SYNC clk_dst rising edges. |
| RST-04 | The reset synchronizer flip-flops shall have the ASYNC_REG attribute. |