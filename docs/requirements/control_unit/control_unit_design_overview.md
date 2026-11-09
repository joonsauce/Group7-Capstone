The control unit runs the accelerator. It reads the model's layer instructions from an instruction memory and, for each layer, sends a compute request to memory management and compute, which load the weights and compute the layer in parallel. It also writes the last layer's results into the output buffer as they are computed, and provides synchronizers for signals and resets that cross clock domains.

## 1. Definitions

**Signals and clocks**

| Term | Definition |
|---|---|
| HI / LO | Logic 1 / logic 0 |
| Asserted / deasserted | A signal is asserted when it is HI and deasserted when it is LO |
| Clock domain | All logic clocked by one clock. The design has three: clk_sys (system clock, used by the inference path and the control unit), clk_pix (camera pixel clock) and clk_disp (display clock) |
| req / ack | Request from the FSM to an inference stage / acknowledge from that stage back to the FSM |
| Request completion | A request completes on the clk rising edge where its req and its ack are both HI; the receiving module asserts ack only when it has finished the requested work |
| Valid/ready handshake | A data transfer happens on a clock rising edge when the sender's valid and the receiver's ready are both HI |
| stage_rst | Reset driven by the FSM to the inference stages (section 6.5) |

**Modules and memories**

| Term | Definition |
|---|---|
| FSM | Finite State Machine: the control block that reads layer instructions and drives the control signals of the inference stages (section 6) |
| Top level | The top-level module of the design, which connects all modules and provides rst, pwr_dn_req and the error status outputs |
| I/O image processing | The module that receives camera frames, resizes them and writes each input tensor to the input buffer |
| Memory management | The module that moves weights from DRAM into the caches and manages the caches |
| Compute | The QTU and the systolic array cores, which run one layer at a time |
| QTU | Quantization Unit: converts values to the precision of the layer being run |
| Systolic array core | One array of multiply-accumulate units that computes a layer's results; there are N_CORES of them |
| Cache | On-chip memory holding a core's weights and layer results; each core has one cache with its own cache controller |
| Object detection | The module that reads the output tensor from the output buffer, decodes the detected boxes and draws them on the display |
| Inference stage | A module on the inference path that the FSM controls or resets: memory management, compute, the cache controllers and the buffer controller |
| DRAM | Off-chip memory that holds the model's weights |
| Input buffer | Memory where I/O image processing writes the input tensor of a frame |
| Output buffer | Memory where the buffer controller writes the output tensor of a frame (section 7) |

**Model and data**

| Term | Definition |
|---|---|
| Frame | One camera image |
| Input tensor | One frame after resizing, stored in the input buffer as the input to the model's first layer |
| Layer number | The position of a model layer, starting at 0 for the first layer, assigned by the model compiler |
| Precision | The integer width a layer is computed in: INT4, INT8 or INT16, meaning signed 4-, 8- or 16-bit integers |
| Result | One RES_W-bit value produced by a systolic array core |
| Output tensor | The TNS_LEN results of the model's last layer for one frame |
| Model compiler | The software tool that converts the trained model into the program of layer instructions and the parameters N_LAYERS and TNS_LEN |
| Layer instruction | A 16-bit word in the instruction memory describing one operation for the FSM to carry out (section 6.3) |
| Instruction memory | Memory inside the control unit holding the layer instructions (section 6.4) |

## 2. Parameters

Values are TBD and will be set with the team. Requirements refer to these names instead of numbers.

| Name | Description | Value |
|---|---|---|
| N_CORES | Number of systolic array cores, equal to the number of cache controllers | TBD |
| RES_W | Width of one result in bits | 64 |
| B | Output buffer address width in bits | TBD |
| TNS_LEN | Number of results in the output tensor of one frame, set by the model compiler | TBD |

Synchronizer parameters are defined in section 5 and FSM parameters in section 6.

## 3. Block Overview

| Block | Purpose |
|---|---|
| Signal Synchronizer | Brings a single-bit signal from another clock domain into a destination clock domain |
| Reset Synchronizer | Produces a reset for one clock domain that asserts immediately and releases on that domain's clock |
| Pipeline Control FSM | Reads layer instructions from the instruction memory and sends compute requests to memory management and compute |
| Buffer Controller | The only writer to the output buffer; writes the last layer's results from the cache controllers in output tensor order as they are computed |

Data path: camera → I/O image processing → input buffer → systolic array cores (weights loaded from DRAM into the caches by memory management, quantized by the QTU) → cache controllers (intermediate layers stay in the caches) → Buffer Controller → output buffer → object detection → display.

Control path: instruction memory → FSM reads one instruction at a time → each COMPUTE instruction sends one request to both memory management and compute, which stream the layer's weights into the caches and compute the layer at the same time.

## 4. General Requirements

| ID | Requirement |
|---|---|
| GeneralRequirement-01 | All control unit logic, other than synchronizer instances, shall run on the system clock through a port named clk that connects to clk_sys. |
| GeneralRequirement-02 | Signal synchronizer and reset synchronizer instances shall run on the destination clock given by their instantiating module. |
| GeneralRequirement-03 | rst shall be active-high. |
| GeneralRequirement-04 | The assertion of rst shall be asynchronous to clk. |
| GeneralRequirement-05 | The deassertion of rst shall be synchronized to clk through a reset synchronizer. |
| GeneralRequirement-06 | While rst is HI, every control unit flip-flop shall be held at its reset value, which is 0 unless a requirement states otherwise. |
| GeneralRequirement-07 | While rst is HI, stage_rst shall be HI, so that the inference stages are held in reset. |
| GeneralRequirement-08 | While rst is HI, all control unit outputs other than stage_rst shall be 0. |
| GeneralRequirement-09 | Signals entering the control unit from another clock domain shall pass through a signal synchronizer. |