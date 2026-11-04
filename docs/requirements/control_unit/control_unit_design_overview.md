The control unit runs the accelerator. It loads the model's layer instructions at startup, decodes them, and uses them to run each layer through the load, compute and store stages as a pipeline. It also collects the final layer's results into the output buffer and streams them to object detection, and provides a reusable synchronizer for signals that cross clock domains.

## 1. Definitions

| Term | Definition |
|---|---|
| FSM | Finite State Machine: the control block that decodes layer instructions and runs the pipeline stages |
| CDC | Clock Domain Crossing: a signal produced by logic on one clock and used by logic on a different, unrelated clock |
| Layer instruction | A fixed-format word describing one layer of the model (section 6.4) |
| Pipeline stage | One of the three stages the FSM runs for each layer: load (memory management fetches the layer's weights into the caches), compute (the QTU and the systolic array cores run the layer) and store (the cache controllers keep the results for the next layer, or send the last layer's results to the output buffer) |
| req / ack | Request from the FSM to a pipeline stage / acknowledge from that stage back to the FSM |
| Valid/ready handshake | A data transfer happens on a clock rising edge when the sender's valid and the receiver's ready are both HI |
| Asserted / deasserted | A signal is asserted when it is HI and deasserted when it is LO |

## 2. Parameters

Values are TBD and will be set with the team. Requirements refer to these names instead of numbers.

| Name | Description | Value |
|---|---|---|
| F_SYS | Maximum system clock (clk_sys) frequency | TBD |
| N_CORES | Number of systolic array cores, equal to the number of cache controllers | TBD |
| RES_W | Width of one systolic array result (bits) | 64 |
| B | Output buffer address width (bits) | TBD |
| CU_BASE | First address of the control unit's configuration range | TBD (agreed in the configuration map) |

Synchronizer parameters are defined in section 5 and FSM parameters in section 6.

## 3. Configuration Range

The control unit uses addresses CU_BASE to CU_BASE + 1FF on the shared configuration interface.

| Offset from CU_BASE | Contents |
|---|---|
| 000 to 1FB | Layer instructions: instruction i, part w at 4i + w (section 6.4) |
| 1FE | Output tensor length TNS_LEN, low 16 bits (section 8) |
| 1FF | Output tensor length TNS_LEN, high 16 bits |

## 4. Block Overview

| Block | Purpose |
|---|---|
| Input Synchronizer | A reusable block, built by the control unit and placed by the modules that need it, that brings single-bit signals and reset release into a destination clock domain |
| Pipeline Control FSM | Fetches and decodes layer instructions and runs the load, compute and store stages as a pipeline |
| MAC Output Coordinator | Collects the last layer's results from the cache controllers, one per systolic array core, and passes them to the buffer controller |
| Buffer Controller | The only writer to the output buffer; writes results and streams them to the object detection box decoder as soon as they are available |

Data path: camera → I/O image processing → input buffer → systolic array cores (weights from memory, quantized by the QTU) → cache controllers → (intermediate layers stay in the caches) → MAC Output Coordinator → Buffer Controller → output buffer → object detection → display.

Control path: layer instructions, loaded into instruction memory at startup → decoded by the FSM → stored in the load, compute and store stage controllers → FSM state transitions that drive each stage's req/ack.

## 5. General Requirements

| ID | Requirement |
|---|---|
| GeneralRequirement-01 | All control unit logic shall run on the system clock, through a port named clk that connects to clk_sys, except Input Synchronizer instances, which shall run on the destination clock given by their instantiating module. |
| GeneralRequirement-02 | rst shall be active-high. rst resets the entire device: while rst is HI, every control unit flip-flop shall be held at its reset value and stage_rst shall be HI, so the inference pipeline stages are also held in reset. |
| GeneralRequirement-03 | Reset shall take effect asynchronously to clk. |
| GeneralRequirement-04 | When rst goes LO, its release shall pass through a reset synchronizer (section 5.5) so that all control unit flip-flops leave reset on the same clock edge. |
| GeneralRequirement-05 | While rst is HI, all internal flip-flops shall be 0, except where a requirement states otherwise. |
| GeneralRequirement-06 | While rst is HI, all outputs shall be 0, except stage_rst, which shall be 1. |
| GeneralRequirement-07 | Signals entering the control unit from another clock domain shall pass through an Input Synchronizer instance. |

## 6. Design Rationale

- **One FSM driven by instructions:** the model compiler describes each layer in an instruction, so the same hardware runs different models by loading different instructions. Quantization settings are a field of the instruction rather than a separate block.
- **Pipelined stages:** the load, compute and store stages work on different layers at the same time, so memory management, compute and storage stay busy instead of waiting for each other.
- **Valid/ready on data paths:** results move from the caches to the output buffer and on to object detection with valid/ready, so a slow receiver only pauses the stage that feeds it, never the whole device.
- **Asynchronous reset with synchronized release:** reset must work even before the clock is stable, so it takes effect immediately. Releasing it on a clock edge stops some flip-flops leaving reset a cycle before others.
- **Timing is not specified here:** clock frequency targets and timing checks will be set once the FPGA and clock plan are fixed, and are verified during implementation.