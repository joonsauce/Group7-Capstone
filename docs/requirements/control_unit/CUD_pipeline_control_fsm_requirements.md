## 6. Pipeline Control FSM

The pipeline control FSM is the single global controller of the accelerator. It runs a program of layer instructions stored in the instruction memory, one instruction per layer. Each instruction says what type of layer to run, its precision and its settings. At power-up the FSM waits for memory management to initialize. When a frame is ready, it reads the instructions one at a time from the start of the program and sends one compute request per layer to both memory management and compute. The model compiler gives each layer's weights their own block in DRAM, and memory management stores where each block starts during startup, so the FSM does not send any weight addresses. Memory management streams each layer's weights while compute runs the layer. Each module decides internally how it carries out the request for each layer type.

### 6.1 Definitions

| Term | Definition |
|---|---|
| Program | The sequence of layer instructions run for each frame, starting at instruction memory address 0 and ending with the instruction whose LAST bit is 1 |
| Init request / compute request | The request made on init_req / init_ack and on comp_req / comp_ack |
| Instruction pointer (IP) | Internal register holding the instruction memory address of the next instruction to read |
| Current instruction | Internal register holding the instruction most recently read from the instruction memory; OP, PREC, K, S, ACT and LAST refer to its fields |
| Layer state | One of the states CONV, POOL or UPSAMPLE |
| Initialized flag | Internal flag that is set when the init request completes and cleared by rst |
| State timer | Internal count of clk cycles since the FSM entered its current state |

### 6.2 Parameters

| Name | Description | Value |
|---|---|---|
| N_INSTR | Number of entries in the instruction memory | TBD |
| T_INIT | Maximum clk cycles in STARTUP waiting for init_ack | TBD |
| T_OUT | Maximum clk cycles in a layer state waiting for comp_ack | TBD |

### 6.3 Instruction Format

Each instruction is 8 bits.

| Bits | Field | Meaning |
|---|---|---|
| [7:6] | OP | Layer type |
| [5:4] | PREC | Precision: 00 = INT4, 01 = INT8, 10 = INT16, 11 = invalid |
| [3] | K | Kernel size: 0 = 1×1, 1 = 3×3 |
| [2] | S | Stride: 0 = 1, 1 = 2 |
| [1] | ACT | Activation: 0 = none, 1 = leaky ReLU |
| [0] | LAST | 1 = last layer of the model |

| OP | Name | Operation | State entered |
|---|---|---|---|
| 00 | NOP | No operation | FETCH |
| 01 | CONV | Run a convolution layer | CONV |
| 10 | POOL | Run a pooling layer | POOL |
| 11 | UPSAMPLE | Run an upsampling layer | UPSAMPLE |

### 6.4 Instruction Memory Requirements

| ID | Requirement |
|---|---|
| IM-01 | The instruction memory shall hold N_INSTR 8-bit entries. |
| IM-02 | The instruction memory shall hold the program before the FSM leaves STARTUP. |
| IM-03 | The FSM shall not write the instruction memory. |
| IM-04 | Every entry after the last instruction of the program shall be 0. |
| IM-05 | The instruction memory shall output the entry at IP one clk cycle after IP is presented. |

### 6.5 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Top-level reset | Asynchronous active-high reset |
| init_req | out | 1 | Memory management | Initialize memory management, including storing where each layer's weights start in DRAM |
| init_ack | in | 1 | Memory management | Initialization finished |
| tensor_ready | in | 1 | I/O image processing (resizer) | An input tensor for a new frame is in the input buffer |
| acc_ready | out | 1 | I/O image processing (resizer) | The FSM can start a new frame |
| comp_req | out | 1 | Memory management, compute | Load the next layer's weights and run the layer |
| comp_type | out | 2 | Memory management, compute | Layer type: OP of the current instruction |
| comp_prec | out | 2 | Compute | Precision: PREC of the current instruction |
| comp_kernel | out | 1 | Compute | Kernel size: K of the current instruction |
| comp_stride | out | 1 | Compute | Stride: S of the current instruction |
| comp_act | out | 1 | Compute | Activation: ACT of the current instruction |
| comp_last | out | 1 | Memory management, compute, cache controllers, buffer controller | The layer being run is the model's last layer |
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
| CONV | Memory management and compute are running a convolution layer. |
| POOL | Memory management and compute are running a pooling layer. |
| UPSAMPLE | Memory management and compute are running an upsampling layer. |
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
| FSM-03 | While rst is HI, IP, the current instruction, the initialized flag and the state timer shall be 0. |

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
| FSM-11 | When OP is not 00 and PREC is 11, the FSM shall enter ERROR with err_code = 011 instead. |
| FSM-12 | When the FSM is in FETCH and IP equals N_INSTR, the FSM shall enter ERROR with err_code = 100. |

**Layer states**

| ID | Requirement |
|---|---|
| FSM-13 | When the FSM enters a layer state, comp_req shall go HI. |
| FSM-14 | comp_type, comp_prec, comp_kernel, comp_stride and comp_act shall always equal OP, PREC, K, S and ACT of the current instruction. |
| FSM-15 | comp_last shall be HI while comp_req is HI and LAST is 1, and LO otherwise. |
| FSM-16 | When the compute request completes and LAST is 0, the FSM shall enter FETCH. |
| FSM-17 | When the compute request completes and LAST is 1, the FSM shall enter IDLE. |
| FSM-18 | When the FSM is in a layer state and the state timer exceeds T_OUT, the FSM shall enter ERROR with err_code = 010. |

**Errors**

| ID | Requirement |
|---|---|
| FSM-19 | When the FSM enters ERROR, err shall go HI and err_code shall be set to the code of the error that caused it (section 6.9). |
| FSM-20 | While the FSM is in ERROR, init_req and comp_req shall be LO and stage_rst shall be HI. |
| FSM-21 | When err_code is 001, the FSM shall remain in ERROR until rst asserts. |
| FSM-22 | When err_code is not 001, the FSM shall enter IDLE one clk cycle after entering ERROR. |
| FSM-23 | err and err_code shall keep their values until they are set to 0 by FSM-08 or by rst. |

**Power-down**

| ID | Requirement |
|---|---|
| FSM-24 | When pwr_dn_req is HI and the FSM is in any state other than POWERDOWN or ERROR, the FSM shall enter POWERDOWN. |
| FSM-25 | While the FSM is in POWERDOWN, no instruction shall be read, and any req that is HI shall remain HI until its request completes. |
| FSM-26 | When the FSM is in POWERDOWN, pwr_dn_req is HI, and init_req and comp_req are both LO, pwr_dn_ack shall be HI. |
| FSM-27 | When the FSM is in POWERDOWN, pwr_dn_req is LO, and init_req and comp_req are both LO, pwr_dn_ack shall go LO and the FSM shall enter IDLE if the initialized flag is set, or STARTUP if it is not. |
| FSM-28 | pwr_dn_ack shall be LO while the FSM is in any state other than POWERDOWN. |
| FSM-29 | stage_rst shall be LO except as required by FSM-02 and FSM-20. |

### 6.9 Error Codes

| err_code | Meaning |
|---|---|
| 000 | No error |
| 001 | Startup timed out |
| 010 | Layer timed out |
| 011 | Invalid instruction |
| 100 | End of instruction memory reached without a LAST instruction |
| 101 to 111 | Invalid error code |