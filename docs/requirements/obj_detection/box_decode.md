# Box Decoder Requirements

## Input Pins
- clk: inference clock (maximum 100 MHz). Comes from clock source.
- rst: active-high reset. Comes from control FSM.
- conf_thr\[7:0]: confidence threshold, 8 bits wide. Comes from control FSM.
- tns_req: tensor value is valid. Comes from inference output buffer.
- tns_data\[7:0]: one INT8 tensor value, 8 bits wide. Comes from inference output buffer.
- tns_last: HI with the last value of the tensor. Comes from inference output buffer.
- cand_ack: candidate accepted. Comes from NMS unit.
- cfg_wr: configuration write enable, HI for one clk cycle per value. Comes from configuration loader.
- cfg_addr\[11:0]: configuration address, 12 bits wide (see the configuration map in [Model Compiler Requirements](model_compiler.md)). Comes from configuration loader.
- cfg_data\[15:0]: configuration value, 16 bits wide. Comes from configuration loader.
- cfg_done: HI once every setting has been loaded. Comes from configuration loader.

## Output Pins
- tns_ack: tensor value accepted. Connects to inference output buffer.
- cand_req: candidate is valid. Connects to NMS unit.
- cand_box\[41:0]: candidate box corners {x_min, y_min, x_max, y_max}, 42 bits wide (11 + 10 + 11 + 10). Connects to NMS unit.
- cand_score\[7:0]: candidate confidence score, 8 bits wide. Connects to NMS unit.
- cand_cls\[6:0]: candidate class index, 7 bits wide (up to 128 classes). Connects to NMS unit.
- cand_end: HI after the last candidate of a tensor. Connects to NMS unit.

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, tns_ack shall be 0.
- When rst asserts, cand_req shall be 0.
- When rst asserts, cand_box, cand_score and cand_cls shall be 0.
- When rst asserts, cand_end shall be 0.
- When rst asserts, all configuration registers shall be cleared, and the settings shall be reloaded before the next tensor.

## Details
- The box decoder shall accept one tensor value per clk cycle.
- For each prediction, the box decoder shall output a box, a confidence score and the most likely class.
- The box decoder shall support the decoding modes below, selected through the configuration interface, so the same hardware can run different model families.
- The anchor-based YOLO mode shall be built and tested first; the other modes shall be added after it.
- Nonlinear functions shall be implemented as three 256-entry lookup tables stored in block RAM: an offset table, a size table and a score table. Their contents are written at startup, so each model can use its own functions.
- Softmax shall be computed with the size table (exponential), an accumulator and a divider, and shall be shared by the distribution and classification modes.
- In classification mode, the box decoder shall output one candidate per tensor, covering the whole model input, with the best class and its confidence.
- The decoding mode, values per prediction, model input size, grid sizes, strides, predictions per cell, anchor sizes, number of classes and all three lookup tables shall be written through cfg_wr, cfg_addr and cfg_data, at the addresses in the configuration map.
- Configuration writes to addresses outside the box decoder's ranges shall be ignored.
- tns_ack shall stay 0 until cfg_done is HI.
- Candidates with a confidence score below conf_thr shall be discarded.
- conf_thr shall be sampled at the start of each tensor and held until the tensor is finished.
- cand_box, cand_score and cand_cls shall stay constant while cand_req is HI and cand_ack is 0.
- cand_end shall be sent once after the last value of each tensor, even if no candidates were found.

## Decoding Modes

| Decoding mode | Box position | Box size | Confidence | Example models |
| --- | --- | --- | --- | --- |
| Anchor-based YOLO | (cell + offset table) × stride | size table × anchor | objectness × class | YOLOv3, v4, v5, v7 |
| Anchor-free YOLO, direct | (cell + offset table) × stride | size table × stride | objectness × class | YOLOX |
| Anchor-free YOLO, distribution | cell centre ± edge distances × stride | each edge: softmax over bins, then weighted sum | class only | YOLOv8 and similar |
| Classification | whole frame | whole frame | softmax over classes | MobileNet, ResNet |

Differences that only change a nonlinear function (for example, YOLOv5's (2 × sigmoid)² box sizes, or YOLOX's unscaled offsets) are handled by loading different table contents, with no extra hardware.
