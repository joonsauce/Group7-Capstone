## 5. Input Synchronizer

The input synchronizer is a reusable block, built by the control unit, that brings signals from one clock domain into another. It is placed by the modules that need it; the I/O image processing module is responsible for integrating it where signals cross clock domains. The block contains a signal synchronizer and a reset synchronizer.

### 5.1 Definitions

| Term | Definition |
|---|---|
| Synchronizer stage | One flip-flop in a series chain, clocked by clk_dst, that gives the previous flip-flop a full clk_dst cycle to settle |
| MTBF | Mean Time Between Failures: the average time between synchronizer failures, where a failure is sync_out showing a value that has not settled to 0 or 1 |
| Instantiating module | The module that places this block in its design and connects its ports |

### 5.2 Parameters

| Name | Description | Value |
|---|---|---|
| N_SYNC | Number of synchronizer stages | TBD (≥ 2) |
| S_WIDTH | Number of independent single-bit signals synchronized | Set by the instantiating module |
| F_DST | Frequency of clk_dst | Set by the instantiating module |
| MTBF_MIN | Minimum acceptable synchronizer MTBF | TBD |

### 5.3 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_dst | in | 1 | Instantiating module | Destination clock: clk_sys, clk_pix or clk_disp |
| rst | in | 1 | Instantiating module | Asynchronous active-high reset |
| sync_in | in | S_WIDTH | Instantiating module | Signals from another clock domain |
| sync_out | out | S_WIDTH | Instantiating module | sync_in synchronized to clk_dst |
| rst_dst | out | 1 | Instantiating module | rst with its release synchronized to clk_dst, for the flip-flops of the destination domain |

### 5.4 Signal Synchronizer Requirements

| ID | Requirement |
|---|---|
| SYN-01 | Each bit of sync_in shall pass through N_SYNC flip-flops in series, all clocked by clk_dst, before driving the matching bit of sync_out. |
| SYN-02 | N_SYNC shall be at least 2. |
| SYN-03 | N_SYNC shall be chosen so that the synchronizer MTBF is at least MTBF_MIN, accounting for F_DST, how often sync_in changes, and the settling characteristics of the FPGA's flip-flops. |
| SYN-04 | Synchronizer flip-flops shall be marked so that synthesis does not retime, duplicate or separate them (for example, the ASYNC_REG attribute). |
| SYN-05 | The bits of sync_in shall be independent single-bit signals; multi-bit values that must be read together shall not pass through this block. |
| SYN-06 | Each bit of sync_in shall remain at the same value for at least 2 clk_dst cycles between changes. |
| SYN-07 | A change on a bit of sync_in shall appear on the matching bit of sync_out within N_SYNC + 1 clk_dst cycles. |
| SYN-08 | While rst is HI, all signal synchronizer flip-flops and sync_out shall be 0. |

### 5.5 Reset Synchronizer Requirements

| ID | Requirement |
|---|---|
| SYN-09 | When rst goes HI, rst_dst shall go HI without waiting for a clk_dst edge. |
| SYN-10 | When rst goes LO, rst_dst shall go LO after N_SYNC clk_dst rising edges. |

### 5.6 Design Rationale

- **At least two stages** a flip-flop sampling a signal from another clock may briefly hold an unsettled value. Each extra stage gives it another clock cycle to settle before the value is used, and N_SYNC is chosen from the MTBF target.
- **Why a second reset output (rst_dst)** rst can go LO at any moment relative to clk_dst. If every flip-flop in a domain used rst directly, some could leave reset one clock edge before others and start in an inconsistent state. rst_dst asserts immediately with rst but releases on a clk_dst edge, so the domain's flip-flops all leave reset together. Each clock domain that uses rst needs its own instance, and its flip-flops use rst_dst as their reset.
- **ASYNC_REG** without it, synthesis may move or duplicate the stage flip-flops, which removes the settling time the stages are there to provide.
- **Single-bit signals only** the bits of a multi-bit value can settle on different cycles and give a value that was never sent, so multi-bit data crosses clock domains through the I/O module's async FIFO instead.