The control unit coordinates the accelerator's pipeline. It brings camera inputs into the chip clock domain, tells each stage (memory, quantization, MAC array, output buffer) when to run, checks that data moves between stages correctly, and stalls the pipeline when the output buffer is full.


## 1. Definitions

FSM - Finite State Machine, Central control block

CDC - Clock Domain Crossing (when a signal made by logic on one clock is used by logic on a different clock)

Stage - one pipeline block controlled by FSM, (quant, memory, MAC, buffer)

FIFO - First in First out

## 2. Parameters

Values are TBD until further notice must research and coordinate. Requirements will refer to the names for now actual numbers.

Add parameter for rows*

| Name | Description | Value |
|---|---|---|
| F_SYS | Maximum chip clock frequency | TBD |
| F_CAM | Maximum camera clock frequency | TBD |
| D | Camera data width (bits) | TBD |
| W | Dynamic (range) MAC result width (bits) can produce different sized outputs, must dynamically adapt | TBD |
| N | Number of MAC array columns | TBD |
| M | Number of MAC array rows | TBD |
| B | Output buffer address width (bits) | TBD |
| DEPTH | Async FIFO depth (entries) | TBD |
| Q_LAT | Quantization latency (chip clock cycles) | TBD |
| T_OUT | Maximum cycles the FSM waits for an ack | TBD |
| MARGIN | Free buffer entries reserved for results already in flight | TBD |

## 3. Block Overview

Input Synchronizer - moves camera data and control into chip clock domain so that it is settled in with the new clock and synchronized

Pipeline control FSM - Issues requests to every stage, tracks each stage, and can stall pipeline when it decides its necessary (output buffer is full typically).

Mac output coordinator - collects data/results from the mac array, flags them that they are correct (valid signal) and then passes them to buffer in correct column order

Buffer Coordinator: writes output to buffer and coordinates when to stall pipeline if buffer is full

Data path: camera → input synchronizer → memory → quantization → MAC array → MAC output coordinator → buffer controller → output buffer.

## 4. General Requirements

| ID | Requirement |
|---|---|
| GeneralRequirement-01 | All logic except the write side of the async FIFO shall run on the chip clock (clk_sys). |
| GeneralRequirement-02 | The reset (rst) shall be active-high (must be prompted) and asynchronous to both (camera and chip) clock so that can happen immediately. |
| GeneralRequirement-03 | When rst is asserted, all internal flip-flops shall reset to 0 unless a requirement below states otherwise. |
| GeneralRequirement-04 | When rst is asserted, all outputs of the module shall be 0. |
| GeneralRequirement-05 | The module shall meet timing at F_SYS on the chip clock and F_CAM on the camera clock. |
