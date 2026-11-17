# Box Decoder Requirements

## Input Pins
- clk_sys: Comes from clock source.
- rst: active-high reset. Comes from control FSM.
- conf_thr: confidence threshold. Comes from config.
- tns_req: tensor value is valid. Comes from inference output buffer.
- tns_data: one INT8 tensor value. Comes from inference output buffer.
- tns_last: HI with the last value of the tensor. Comes from inference output buffer.
- cand_ack: candidate accepted. Comes from NMS unit.
- cfg_wr: configuration write enable, HI for one clk cycle per value. Comes from configuration loader.
- cfg_addr: configuration address (see the configuration map in [Model Compiler Requirements](model_compiler.md)). Comes from configuration loader.
- cfg_data: configuration value. Comes from configuration loader.
- cfg_done: HI once every setting has been loaded. Comes from configuration loader.

## Output Pins
- tns_ack: tensor value accepted. Connects to inference output buffer.
- cand_req: candidate is valid. Connects to NMS unit.
- cand_box: candidate box corners {x_min, y_min, x_max, y_max}. Connects to NMS unit.
- cand_score: candidate confidence score. Connects to NMS unit.
- cand_cls: candidate class index (up to 128 classes). Connects to NMS unit.
- cand_end: HI after the last candidate of a tensor. Connects to NMS unit.

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, tns_ack shall be 0.
- When rst asserts, cand_req shall be 0.
- When rst asserts, cand_box, cand_score and cand_cls shall be 0.
- When rst asserts, cand_end shall be 0.
- When rst asserts, all configuration registers shall be cleared. The lookup tables in block RAM are not cleared, but shall be treated as invalid until they are reloaded.

## Details
- The box decoder shall accept one tensor value per clk cycle.
- For each prediction, the box decoder shall output a box, a confidence score and the most likely class.
- The box decoder shall support the decoding modes below, selected through the configuration interface, so the same hardware can run different model families.
- The anchor-based YOLO mode shall be built and tested first; the other modes shall be added after it.
- Nonlinear functions shall be implemented as three 256-entry lookup tables stored in block RAM: an offset table, a size table and a score table. Their contents are written at startup, so each model can use its own functions. See Selected Approach.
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

## Selected Approach

**Lookup table [1].** The sigmoid, exponential and offset functions are read from tables that the model compiler fills at startup.

- A lookup takes one clock cycle.
- The compiler folds dequantization into the same table, so no separate multiplier is needed.
- Switching models only means loading different table contents, so any function a model uses is supported.
- The cost is block RAM, which grows with the precision of the tensor values.

## Implementation

The box decoder is built as six blocks, in the order the data passes through them.

1. **Input interface.** Accepts tensor values with the tns_req / tns_ack handshake. The order of the values only has to be fixed and known, and is agreed with the compute module.
2. **Tensor buffer.** Writes each output tensor into block RAM as it arrives, with one region per output head.
3. **Read address generator.** Once a tensor is complete, walks it by head, row, column and prediction, and reads all the values of one prediction together: box values, objectness, class scores and, in distribution mode, every bin. Grid sizes, strides and the base address of each head come from configuration.
4. **Lookup tables.** The offset, size and score tables in block RAM, written at startup. Each lookup takes one clock cycle.
5. **Mode datapath.** One of the decoding modes, selected by configuration. It adds the cell position, multiplies by the stride or anchor, and multiplies objectness by class score. The softmax unit (size table, accumulator and divider) is shared by the distribution and classification modes.
6. **Score threshold and candidate buffer.** Discards predictions below conf_thr and holds the rest in a FIFO for the NMS unit, ending each tensor with cand_end.

- Buffering the tensor adds block RAM and latency, but it lets the decoder read values in the order it needs and gives the distribution mode all of a box's bins together.
- The blocks shall be built in this order, each with its own testbench, using the model compiler's reference outputs as test inputs.

## References

[1] M. T. Tommiska, "Efficient digital implementation of the sigmoid function for reprogrammable logic," *IEE Proc. Comput. Digit. Tech.*, vol. 150, no. 6, pp. 403–411, Nov. 2003.
