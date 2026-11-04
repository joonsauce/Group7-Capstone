## 6. Pipeline Control FSM

### 6.1 Overview

The pipeline control FSM runs the accelerator from a list of layer instructions. At power-up it waits for the weights and the instructions to be loaded. When a frame is ready, it fetches and decodes one instruction per layer and passes each layer through three stages: load, compute and store. Each stage has its own controller, so the stages work on different layers at the same time. A stage that is blocked waits on its own, without stopping the other stages.

| Stage | Work for one layer | Module that does the work |
|---|---|---|
| Load | Fetch the layer's weights from DRAM into the caches | Memory management |
| Compute | Quantize the inputs and run the layer on the systolic array cores | Compute optimization |
| Store | Keep the layer's results in the caches for the next layer, or send the last layer's results to the output buffer | Memory management (cache controllers) |

### 6.2 Definitions

| Term | Definition |
|---|---|
| Layer instruction | A fixed-format word describing one layer: what to load, how to compute it and where to store the result (section 6.4) |
| Instruction memory | Storage in the control unit holding up to N_INSTR layer instructions, written at power-up |
| Instruction pointer | Address in instruction memory of the next instruction to decode |
| Stage controller | The part of the FSM that drives one stage (load, compute or store) through its states |
| Layer in flight | A layer that has been decoded and has not yet finished its store stage |

### 6.3 Parameters

| Name | Description | Value |
|---|---|---|
| N_INSTR | Maximum number of instructions in instruction memory | TBD (at most 127) |
| IP_W | Width of the instruction pointer (bits), at least log2(N_INSTR) | TBD |
| T_INIT | Maximum clk cycles to wait for init_ack | TBD |
| T_OUT | Maximum clk cycles to wait for any other ack | TBD |

### 6.4 Layer Instruction Format (proposed, to be agreed with memory management and object detection)

Each instruction is 64 bits.

| Bits | Field | Description |
|---|---|---|
| [63:60] | OP | Operation: 0001 = LAYER, 1111 = END; all other values are invalid |
| [59:58] | PREC | Quantization precision for this layer: 00 = INT4, 01 = INT8, 10 = INT16, 11 = invalid |
| [57] | DST | Where results are stored: 0 = cache, as input to the next layer; 1 = output buffer |
| [56] | — | Reserved, 0 |
| [55:32] | W_ADDR | DRAM address of this layer's weights |
| [31:16] | TILES | Number of tiles in this layer |
| [15:0] | — | Reserved, 0 |

Instructions are produced by the model compiler and written into instruction memory through the configuration interface during STARTUP, at addresses CU_BASE + 4i + w, where i is the instruction number and w (0 to 3) selects a 16-bit part, w = 0 being bits [15:0] (section 3).

### 6.5 Interface

The clock port is named clk; it connects to clk_sys at the top level.

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk | in | 1 | clk_sys | System clock |
| rst | in | 1 | Top-level reset | Asynchronous active-high reset |
| cfg_wr | in | 1 | Configuration loader | Write cfg_data into instruction memory at cfg_addr |
| cfg_addr | in | 12 | Configuration loader | Configuration address |
| cfg_data | in | 16 | Configuration loader | Configuration value |
| cfg_done | in | 1 | Configuration loader | Every instruction and setting has been written |
| init_req | out | 1 | Memory management | Request that weights and quantization parameters be loaded into DRAM |
| init_ack | in | 1 | Memory management | Weights and quantization parameters are in DRAM |
| tensor_ready | in | 1 | I/O resizer | A resized frame is ready for inference |
| acc_ready | out | 1 | I/O resizer | The accelerator can accept a new frame |
| load_req | out | 1 | Memory management | Load one layer's weights |
| load_addr | out | 24 | Memory management | W_ADDR of the layer being loaded |
| load_tiles | out | 16 | Memory management | TILES of the layer being loaded |
| load_ack | in | 1 | Memory management | The requested weights are in the caches |
| comp_req | out | 1 | Compute optimization | Compute one layer |
| comp_prec | out | 2 | Compute optimization | PREC of the layer being computed |
| comp_tiles | out | 16 | Compute optimization | TILES of the layer being computed |
| comp_ack | in | 1 | Compute optimization | The layer has been computed |
| store_req | out | 1 | Memory management (cache controllers) | Store one layer's results |
| store_dst | out | 1 | Memory management (cache controllers) | DST of the layer being stored |
| store_ack | in | 1 | Memory management (cache controllers) | The layer's results have been stored, or sent to the MAC output coordinator if DST = 1 |
| pwr_dn_req | in | 1 | Top-level power-down pin | Request that the accelerator power down |
| pwr_dn_ack | out | 1 | Top-level status | The accelerator has finished powering down |
| stage_rst | out | 1 | Memory management, compute optimization, buffer controller | Reset to the inference pipeline; not connected to the video path |
| err | out | 1 | Top-level status | An error has occurred |
| err_code | out | 3 | Top-level status | Which error occurred (section 6.9) |

### 6.6 States

The FSM has one main controller and three stage controllers.

**Main controller**

| State | Description |
|---|---|
| STARTUP | Entered on reset, including the power-on reset, so it is the state during power-up. Stages are released from reset, and weights, quantization parameters and instructions are loaded. Inference cannot start. |
| IDLE | Everything is loaded and no frame is being processed. acc_ready is HI. |
| RUN | Instructions are being decoded and layers are moving through the stages. |
| DRAIN | Power-down has been requested; no new instructions are decoded and layers in flight are finished. |
| POWERDOWN | All stages are held in reset and no requests are issued. |
| ERROR | An error has occurred; all requests are stopped and err_code reports the cause. |

**Stage controllers** (load, compute and store each have their own)

| State | Description |
|---|---|
| FREE | The stage has no layer and can accept one |
| BUSY | The stage's req is HI and it is waiting for the matching ack |
| HOLD | The stage has finished its layer and is waiting for the next stage to take it |

### 6.7 Handshake Requirements

These apply to each req/ack pair: init_req/init_ack, load_req/load_ack, comp_req/comp_ack and store_req/store_ack. All signals in a pair are on clk, so a request completes in a single phase.

| ID | Requirement |
|---|---|
| HS-01 | Only the FSM shall drive init_req, load_req, comp_req and store_req. |
| HS-02 | A request shall complete on a clk rising edge when the req and its matching ack are both HI. |
| HS-03 | Once asserted, each req shall remain HI until its request completes. |
| HS-04 | After a request completes, its req shall go LO on the same clk edge unless the next request for that stage starts on that edge. |
| HS-05 | load_addr, load_tiles, comp_prec, comp_tiles and store_dst shall remain stable while their req is HI. |

### 6.8 FSM Requirements

**Power-up**

| ID | Requirement |
|---|---|
| FSM-01 | When rst asserts, the main controller shall enter STARTUP, all stage controllers shall enter FREE and stage_rst shall assert, without waiting for a clk edge. |
| FSM-02 | When rst deasserts, stage_rst shall deassert on the next clk rising edge. |
| FSM-03 | When cfg_wr is HI on a clk rising edge and cfg_addr is between CU_BASE and CU_BASE + 1FB, cfg_data shall be written into instruction memory at the instruction and part selected by cfg_addr; writes to other addresses shall be ignored. |
| FSM-04 | When the main controller is in STARTUP and stage_rst is LO, init_req shall assert. |
| FSM-05 | When the main controller is in STARTUP, init_ack has been received and cfg_done is HI, the main controller shall enter IDLE. |

**Starting a frame**

| ID | Requirement |
|---|---|
| FSM-06 | acc_ready shall be HI while the main controller is in IDLE, and LO otherwise. |
| FSM-07 | When the main controller is in IDLE and tensor_ready is HI, the main controller shall set the instruction pointer to 0 and enter RUN. |

**Decoding instructions**

| ID | Requirement |
|---|---|
| FSM-08 | While the main controller is in RUN and the load stage controller is FREE, the FSM shall decode the instruction at the instruction pointer. |
| FSM-09 | When a decoded instruction has OP = LAYER, the FSM shall give it to the load stage controller and increase the instruction pointer by 1. |
| FSM-10 | When a decoded instruction has OP = END, the FSM shall stop decoding until the next frame starts. |
| FSM-11 | When OP = END has been decoded and all three stage controllers are FREE, the main controller shall enter IDLE. |

**Pipelined stages**

| ID | Requirement |
|---|---|
| FSM-12 | Each stage controller shall hold the decoded fields of its own layer, so that up to three layers are in flight at the same time. |
| FSM-13 | When the load stage controller receives a layer, it shall enter BUSY and assert load_req with load_addr = W_ADDR and load_tiles = TILES. |
| FSM-14 | When the compute stage controller is FREE and the load stage controller is in HOLD, the layer shall move to the compute stage controller, the load stage controller shall enter FREE, and the compute stage controller shall enter BUSY and assert comp_req with comp_prec = PREC and comp_tiles = TILES. |
| FSM-15 | When the store stage controller is FREE and the compute stage controller is in HOLD, the layer shall move to the store stage controller, the compute stage controller shall enter FREE, and the store stage controller shall enter BUSY and assert store_req with store_dst = DST. |
| FSM-16 | When a stage controller in BUSY receives its ack, it shall enter HOLD; the store stage controller shall instead enter FREE. |
| FSM-17 | A stage controller in HOLD shall not affect the states of the other stage controllers. |
| FSM-18 | Layers shall complete each stage in the order they were decoded. |

**Errors**

| ID | Requirement |
|---|---|
| FSM-19 | When init_req has been HI for T_INIT clk cycles without init_ack, the main controller shall enter ERROR with err_code = 001. |
| FSM-20 | When load_req has been HI for T_OUT clk cycles without load_ack, the main controller shall enter ERROR with err_code = 010. |
| FSM-21 | When comp_req has been HI for T_OUT clk cycles without comp_ack, the main controller shall enter ERROR with err_code = 011. |
| FSM-22 | When store_req has been HI for T_OUT clk cycles without store_ack, the main controller shall enter ERROR with err_code = 100. |
| FSM-23 | When a decoded instruction has an invalid OP or PREC value, the main controller shall enter ERROR with err_code = 101. |
| FSM-24 | While the main controller is in ERROR, err shall be HI, err_code shall hold its value, and init_req, load_req, comp_req and store_req shall be LO. |
| FSM-25 | While the main controller is not in ERROR, err and err_code shall be 0. |
| FSM-26 | The main controller shall leave ERROR only when rst asserts. |

**Power-down**

| ID | Requirement |
|---|---|
| FSM-27 | When pwr_dn_req goes HI while the main controller is in IDLE or RUN, the main controller shall enter DRAIN. |
| FSM-28 | While the main controller is in DRAIN, no new instruction shall be decoded, and layers in flight shall continue through their stages. |
| FSM-29 | When the main controller is in DRAIN and all three stage controllers are FREE, the main controller shall enter POWERDOWN. |
| FSM-30 | While the main controller is in POWERDOWN, stage_rst and pwr_dn_ack shall be HI, and init_req, load_req, comp_req and store_req shall be LO. |
| FSM-31 | When pwr_dn_req goes LO while the main controller is in POWERDOWN, pwr_dn_ack shall go LO and the main controller shall enter STARTUP. |

### 6.9 Error Codes

| err_code | Cause |
|---|---|
| 000 | No error |
| 001 | Power-up load timed out (init_ack not received within T_INIT) |
| 010 | Load stage timed out |
| 011 | Compute stage timed out |
| 100 | Store stage timed out |
| 101 | Invalid instruction |
| 110, 111 | Reserved |

### 6.10 Design Rationale

- **Instruction-driven:** the model compiler describes each layer in an instruction, so the same hardware can run different models by loading different instructions, without re-synthesis.
- **STARTUP before IDLE:** after reset, DRAM does not yet hold the weights and instruction memory is empty. Entering STARTUP first means IDLE always means "ready to run", so a frame can never be computed on uninitialized memory.
- **Three stage controllers:** while the compute stage works on layer n, the load stage can fetch layer n + 1 and the store stage can write layer n − 1, so all three modules stay busy instead of waiting for each other.
- **HOLD instead of a global stall:** if one stage is slow, only the stages behind it wait. Stopping the whole pipeline would leave work undone, which is the same as being idle.
- **Separate timeouts and error codes:** loading everything at power-up takes far longer than loading one layer, so it has its own limit (T_INIT). err_code tells the user which stage failed instead of a single error bit.
- **Power-down drains first:** like a phone or computer shutting down, the FSM stops taking new work, finishes the work in progress, then switches the stages off and confirms with pwr_dn_ack. DRAM may lose its contents while powered down, so waking up goes through STARTUP again.
- **Video path not on stage_rst:** stage_rst resets only the inference pipeline, so powering down or restarting inference does not blank the display.