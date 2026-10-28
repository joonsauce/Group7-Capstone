The control unit coordinates the accelerator's pipeline. It synchronizes control signals from other clock domains to the system clock (clk_sys), tells each pipeline stage when to run, checks that data moves between stages correctly, and stalls the pipeline when the output buffer is full.

## 1. Definitions

| Term | Definition |
|---|---|
| FSM | Finite State Machine: the central control block that sequences the pipeline |
| CDC | Clock Domain Crossing: a signal produced by logic on one clock and used by logic on a different, unrelated clock |
| FIFO | First-In-First-Out buffer: a storage structure whose entries are read out in the same order they were written |
| Pipeline stage | A block the FSM controls: memory (mem_req/mem_ack), quantization (quant_en) and the MAC array (mac_req/mac_ack) |
| req / ack | Request from the FSM to a pipeline stage / acknowledge from that stage back to the FSM |
| Asserted / deasserted | A signal is asserted when it is HI and deasserted when it is LO |

## 2. Parameters

Values are TBD and will be set with the team once the array size and clocks are chosen. Requirements refer to these names instead of numbers.

| Name | Description | Value |
|---|---|---|
| F_SYS | Maximum system clock (clk_sys) frequency | TBD |
| N | Number of MAC array columns | TBD |
| B | Output buffer address width (bits) | TBD |
| Q_LAT | Quantization latency (clk_sys cycles) | TBD |
| T_OUT | Maximum clk_sys cycles the FSM waits for an ack | TBD |
| MARGIN | Free output buffer entries reserved for results already in the pipeline | TBD |

Synchronizer parameters (N_SYNC, S_WIDTH, MTBF_MIN) are defined in section 5, and layer parameters (N_LAYERS, L_W, QI_W, R_W) in section 9.

## 3. Block Overview

| Block | Purpose |
|---|---|
| Input Synchronizer | A reusable block that handles CDC by bringing signals into a destination clock domain; instantiated wherever signals cross clock domains |
| Pipeline Control FSM | Sends requests to each pipeline stage, tracks each stage's acknowledge, and stalls the pipeline when the output buffer is full |
| MAC Output Coordinator | Collects MAC results from the cache controllers and passes them to the Buffer Controller in column order |
| Buffer Controller | The only writer to the output buffer; writes results and tells the FSM when the buffer is full |
| QTU Instructions | Stores one QTU instruction per layer, loaded from the configuration image, and gives the current layer's instruction to the QTU |

Data path: camera → I/O input interface (async FIFO) → input buffer → quantization → MAC array (weights from memory) → cache controllers → MAC Output Coordinator → Buffer Controller → output buffer → object detection → output processing → display.

Control path: Pipeline Control FSM → pipeline stages; QTU Instructions → QTU.

## 4. General Requirements

| ID | Requirement |
|---|---|
| GeneralRequirement-01 | All logic in the control unit shall run on clk_sys, except Input Synchronizer instances, which shall run on the destination clock given by their instantiating module. |
| GeneralRequirement-02 | rst shall be active-high: the module shall be held in reset while rst is HI. |
| GeneralRequirement-03 | Reset shall take effect asynchronously to clk_sys. |
| GeneralRequirement-04 | When rst goes LO, reset release shall pass through a reset synchronizer (section 5.5) clocked by clk_sys, so all flip-flops leave reset on the same clock edge. |
| GeneralRequirement-05 | While rst is HI, all internal flip-flops shall be 0, except where a requirement states otherwise. |
| GeneralRequirement-06 | While rst is HI, all outputs shall be 0, except stage_rst, which shall be 1. |
| GeneralRequirement-07 | Post-synthesis static timing analysis shall report setup slack of at least 10% of the clock period on all paths at F_SYS. |
| GeneralRequirement-08 | Post-synthesis static timing analysis shall report hold slack ≥ 0 on all paths. |
| GeneralRequirement-09 | Signals entering the control unit from another clock domain shall pass through an Input Synchronizer instance, and the path into its first stage shall be excluded from setup and hold analysis. |