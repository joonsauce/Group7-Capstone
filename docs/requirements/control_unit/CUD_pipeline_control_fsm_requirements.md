## 6. Pipeline Control FSM

The pipeline control FSM is the single global controller of the accelerator. It runs a program of layer instructions stored in the instruction memory. At power-up it waits for memory management to initialize. When a frame is ready, it reads the instructions one at a time from the start of the program. For each COMPUTE instruction it sends one compute request to both memory management and compute: memory management streams the layer's weights from DRAM into the caches while compute processes the weights already loaded, so loading and computing run in parallel. Each module decides internally how it carries out the request.

### 6.1 Definitions

| Term | Definition |
|---|---|
| Program | The sequence of layer instructions run for each frame, starting at instruction memory address 0 and ending with END |
| Init request / compute request | The request made on init_req / init_ack and on comp_req / comp_ack |
| Instruction pointer (IP) | Internal register holding the instruction memory address of the next instruction to read |
| Current instruction | The instruction most recently read from the instruction memory; OP and ARG refer to its fields |
| Precision register | Internal 2-bit register holding the precision set by the last PREC instruction |
| Initialized flag | Internal flag that is set when the init request completes and cleared by rst |
| State timer | Internal count of clk cycles since the FSM entered its current state |

### 6.2 Parameters

| Name | Description | Value |
|---|---|---|
| N_INSTR | Number of entries in the instruction memory | TBD |
| N_LAYERS | Number of layers in the model, set by the model compiler; at most 2^14 | TBD |
| T_INIT | Maximum clk cycles in STARTUP waiting for init_ack | TBD |
| T_OUT | Maximum clk cycles in COMPUTE waiting for comp_ack | TBD |

### 6.3 Instruction Format

Each instruction is 16 bits.

| Bits | Field | Meaning |
|---|---|---|
| [15:14] | OP | Operation |
| [13:0] | ARG | Argument of the operation |

| OP | Name | Operation | Valid ARG | State entered |
|---|---|---|---|---|
| 00 | Invalid | Invalid instruction | None | ERROR |
| 01 | PREC | Set the precision of the following COMPUTE instructions | 0 = INT4, 1 = INT8, 2 = INT16 | PREC |
| 10 | COMPUTE | Load the weights of layer ARG and run layer ARG | 0 to N_LAYERS − 1 | COMPUTE |
| 11 | END | End of the program for this frame | 0 | IDLE |

An instruction whose ARG is not a valid value for its OP is an invalid instruction.

### 6.4 Instruction Memory Requirements

| ID | Requirement |
|---|---|
| IM-01 | The instruction memory shall hold N_INSTR 16-bit entries. |
| IM-02 | The instruction memory shall hold the program before the FSM leaves STARTUP. |
| IM-03 | The FSM shall not write the instruction memory. |
| IM-04 | Every entry after the last instruction of the program shall hold END (C000 hex). |
| IM-05 | The instruction memory shall output the entry at IP one clk cycle after IP is presented. |

### 6.5 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Top-level reset | Asynchronous active-high reset |
| init_req | out | 1 | Memory management | Initialize memory management so that the model's weights are available in DRAM |
| init_ack | in | 1 | Memory management | Initialization finished |
| tensor_ready | in | 1 | I/O image processing (resizer) | An input tensor for a new frame is in the input buffer |
| acc_ready | out | 1 | I/O image processing (resizer) | The FSM can start a new frame |
| comp_req | out | 1 | Memory management, compute | Load the weights of one layer and run it |
| comp_layer | out | 14 | Memory management, compute | Layer number of the compute request |
| comp_prec | out | 2 | Compute | Precision: 00 INT4, 01 INT8, 10 INT16 |
| comp_last | out | 1 | Memory management, compute, cache controllers, buffer controller | The compute request is for the model's last layer |
| comp_ack | in | 1 | Compute | The layer has finished, including sending its results to the caches or, for the last layer, to the buffer controller |
| pwr_dn_req | in | 1 | Top level | Request to power down |
| pwr_dn_ack | out | 1 | Top level | Powered down: no requests are in progress |
| stage_rst | out | 1 | Inference stages | Reset for the inference stages |
| err | out | 1 | Top-level status | An error has occurred |
| err_code | out | 3 | Top-level status | Which error occurred (section 6.9) |

### 6.6 States

| State | Description |
|---|---|
| STARTUP | Entered on reset, including the power-on reset, so it is the state during power-up. Memory management initializes. No frame can start. |
| IDLE | Waiting for the input tensor of a new frame. |
| FETCH | Reading the instruction at IP from the instruction memory. |
| PREC | Carrying out PREC: setting the precision register. |
| COMPUTE | Carrying out COMPUTE: memory management and compute are loading and running one layer. |
| POWERDOWN | Power-down requested: waiting for any request in progress, then holding with no requests issued. Nothing is reset. |
| ERROR | An error stopped the current frame. |

### 6.7 Handshake Requirements

| ID | Requirement |
|---|---|
| HS-01 | Only the FSM shall drive init_req and comp_req. |
| HS-02 | A request shall complete on the clk rising edge where its req and its ack are both HI. The receiving module shall assert ack only when it has finished the requested work. |
| HS-03 | Once asserted, each req shall remain HI until its request completes, except when the FSM enters ERROR. |
| HS-04 | Each req shall go LO on the clk rising edge on which its request completes. |
| HS-05 | Each req shall be LO for at least one clk cycle between two requests. |

### 6.8 FSM Requirements

**Reset**

| ID | Requirement |
|---|---|
| FSM-01 | When rst asserts, the FSM shall enter STARTUP without waiting for a clk edge. |
| FSM-02 | While rst is HI, stage_rst shall be HI. |
| FSM-03 | While rst is HI, IP, the precision register, the initialized flag and the state timer shall be 0. |

**Startup**

| ID | Requirement |
|---|---|
| FSM-04 | While the FSM is in STARTUP, init_req shall be HI until the init request completes. |
| FSM-05 | When the init request completes, the initialized flag shall be set and the FSM shall enter IDLE. |
| FSM-06 | When the FSM is in STARTUP and the state timer exceeds T_INIT, the FSM shall enter ERROR with err_code = 001. |

**Frame start**

| ID | Requirement |
|---|---|
| FSM-07 | acc_ready shall be HI while the FSM is in IDLE, and LO otherwise. |
| FSM-08 | When the FSM is in IDLE and tensor_ready is HI, IP shall be set to 0, err and err_code shall be set to 0, and the FSM shall enter FETCH. |

**Fetch**

| ID | Requirement |
|---|---|
| FSM-09 | While the FSM is in FETCH, IP shall be presented to the instruction memory. |
| FSM-10 | One clk cycle after the FSM enters FETCH, the instruction at IP shall become the current instruction, IP shall increase by 1, and the FSM shall enter the state given for OP in section 6.3. |
| FSM-11 | When OP is 00, the FSM shall enter ERROR with err_code = 011. |

**PREC**

| ID | Requirement |
|---|---|
| FSM-12 | When the FSM is in PREC and ARG is 0, 1 or 2, the precision register shall be set to ARG[1:0] and the FSM shall enter FETCH. |
| FSM-13 | When the FSM is in PREC and ARG is any other value, the FSM shall enter ERROR with err_code = 011. |
| FSM-14 | comp_prec shall always equal the precision register. |

**COMPUTE**

| ID | Requirement |
|---|---|
| FSM-15 | When the FSM enters COMPUTE and ARG is less than N_LAYERS, comp_req shall go HI and comp_layer shall be set to ARG. |
| FSM-16 | When the FSM enters COMPUTE and ARG is N_LAYERS or more, the FSM shall enter ERROR with err_code = 011. |
| FSM-17 | comp_layer shall not change while comp_req is HI. |
| FSM-18 | comp_last shall be HI while comp_req is HI and comp_layer equals N_LAYERS − 1, and LO otherwise. |
| FSM-19 | When the compute request completes, the FSM shall enter FETCH. |
| FSM-20 | When the FSM is in COMPUTE and the state timer exceeds T_OUT, the FSM shall enter ERROR with err_code = 010. |

**END**

| ID | Requirement |
|---|---|
| FSM-21 | When OP is END and ARG is 0, the FSM shall enter IDLE. |
| FSM-22 | When OP is END and ARG is not 0, the FSM shall enter ERROR with err_code = 011. |

**Errors**

| ID | Requirement |
|---|---|
| FSM-23 | When the FSM enters ERROR, err shall go HI and err_code shall be set to the code of the error that caused it (section 6.9). |
| FSM-24 | While the FSM is in ERROR, init_req and comp_req shall be LO and stage_rst shall be HI. |
| FSM-25 | When err_code is 001, the FSM shall remain in ERROR until rst asserts. |
| FSM-26 | When err_code is not 001, the FSM shall enter IDLE one clk cycle after entering ERROR. |
| FSM-27 | err and err_code shall keep their values until they are set to 0 by FSM-08 or by rst. |

**Power-down**

| ID | Requirement |
|---|---|
| FSM-28 | When pwr_dn_req is HI and the FSM is in any state other than POWERDOWN or ERROR, the FSM shall enter POWERDOWN. |
| FSM-29 | While the FSM is in POWERDOWN, no instruction shall be read, and any req that is HI shall remain HI until its request completes. |
| FSM-30 | When the FSM is in POWERDOWN, pwr_dn_req is HI, and init_req and comp_req are both LO, pwr_dn_ack shall be HI. |
| FSM-31 | When the FSM is in POWERDOWN, pwr_dn_req is LO, and init_req and comp_req are both LO, pwr_dn_ack shall go LO and the FSM shall enter IDLE if the initialized flag is set, or STARTUP if it is not. |
| FSM-32 | pwr_dn_ack shall be LO while the FSM is in any state other than POWERDOWN. |
| FSM-33 | stage_rst shall be LO except as required by FSM-02 and FSM-24. |

### 6.9 Error Codes

| err_code | Meaning |
|---|---|
| 000 | No error |
| 001 | Startup timed out |
| 010 | Compute timed out |
| 011 | Invalid instruction |
| 100 to 111 | Invalid error code |