## 9. QTU Instructions

The control unit gives the quantization unit (QTU) one QTU instruction per layer. The instructions are stored in a layer table that is loaded from the configuration image at startup, and the FSM selects the current layer's instruction with layer_idx.

### 9.1 Definitions

| Term | Definition |
|---|---|
| QTU instruction | A fixed-format word holding one layer's quantization settings; it is a settings word, not a program step |
| Layer | One layer of the neural network model, processed as one or more MAC requests |
| Layer table | Storage in the control unit holding one entry per layer: the layer's QTU instruction and its number of MAC requests |
| Configuration image | Model settings produced by the model compiler and loaded through the config loader at startup |

### 9.2 Parameters

| Name | Description | Value |
|---|---|---|
| N_LAYERS | Maximum number of layers the layer table holds | TBD |
| L_W | Width of layer_idx (bits), at least log2(N_LAYERS) | TBD |
| QI_W | Width of a QTU instruction (bits) | 16 |
| R_W | Width of each layer's MAC request count (bits) | TBD |

### 9.3 QTU Instruction Format

| Bits | Field | Description |
|---|---|---|
| [1:0] | PREC | Output precision: 00 = INT4, 01 = INT8, 10 = INT16, 11 = reserved |
| [15:2] | — | Reserved for further QTU settings, to be defined with the compute module |

### 9.4 Layer Table Address Map

| cfg_addr | Contents |
|---|---|
| 2k | QTU instruction for layer k |
| 2k + 1 | MAC request count for layer k |

### 9.5 Interface

| Signal | Dir | Width | From / To | Description |
|---|---|---|---|---|
| clk_sys | in | 1 | FPGA oscillator | System clock |
| rst | in | 1 | Reset source | Asynchronous reset |
| cfg_wr | in | 1 | Config loader | Write cfg_data into the layer table at cfg_addr |
| cfg_addr | in | 12 | Config loader | Layer table address |
| cfg_data | in | 16 | Config loader | Layer table data |
| layer_idx | in | L_W | Pipeline control FSM | Index of the current layer |
| quant_en | in | 1 | Pipeline control FSM | Quantization is enabled |
| layer_reqs | out | R_W | Pipeline control FSM | MAC request count for the current layer |
| last_layer | out | 1 | Pipeline control FSM | HI when the current layer is the last layer of the model |
| qtu_instr | out | QI_W | Quantization (QTU) | QTU instruction for the current layer |

### 9.6 Requirements

| ID | Requirement |
|---|---|
| QI-01 | While cfg_wr is HI on a clk_sys rising edge, cfg_data shall be written into the layer table at cfg_addr. |
| QI-02 | Layer table entries shall be stored at the addresses in section 9.4. |
| QI-03 | qtu_instr shall equal the QTU instruction stored for layer_idx. |
| QI-04 | layer_reqs shall equal the MAC request count stored for layer_idx. |
| QI-05 | qtu_instr shall not change while quant_en is HI. |
| QI-06 | Reserved bits of a QTU instruction shall be 0. |
| QI-07 | A layer table entry whose MAC request count is 0 shall mark the end of the model. |
| QI-08 | last_layer shall be HI when layer_idx is N_LAYERS − 1 or when the MAC request count stored for layer_idx + 1 is 0. |
| QI-09 | While rst is HI, qtu_instr, layer_reqs and last_layer shall be 0. |
