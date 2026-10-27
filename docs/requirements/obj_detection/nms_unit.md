# NMS Unit Requirements

## Input Pins
- clk: inference clock (maximum 100 MHz). Comes from clock source.
- rst: active-high reset. Comes from config.
- iou_thr: IoU threshold. Comes from config.
- cand_req: candidate is valid. Comes from box decoder.
- cand_box: candidate box corners {x_min, y_min, x_max, y_max}. Comes from box decoder.
- cand_score: candidate confidence score. Comes from box decoder.
- cand_cls: candidate class index (up to 128 classes). Comes from box decoder.
- cand_end: HI after the last candidate of a tensor. Comes from box decoder.
- res_free: the overlay renderer is ready for new results. Comes from overlay renderer.
- cfg_wr: configuration write enable, HI for one clk cycle per value. Comes from configuration loader.
- cfg_addr: configuration address (see the configuration map in [Model Compiler Requirements](model_compiler.md)). Comes from configuration loader.
- cfg_data: configuration value. Comes from configuration loader.
- cfg_done: HI once every setting has been loaded. Comes from configuration loader.

## Output Pins
- cand_ack: candidate accepted. Connects to box decoder.
- res_wr: result write enable. Connects to overlay renderer.
- res_idx: result entry index (16 entries). Connects to overlay renderer.
- res_data: result entry {valid, class, confidence, box}. Connects to overlay renderer.
- res_commit: all results for this tensor have been written. Connects to overlay renderer.

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, cand_ack shall be 0.
- When rst asserts, res_wr shall be 0.
- When rst asserts, res_idx and res_data shall be 0.
- When rst asserts, res_commit shall be 0.
- When rst asserts, the stored candidate list shall be empty.
- When rst asserts, all configuration registers shall be cleared, and the settings shall be reloaded before the next tensor.

## Details
- The NMS unit shall store up to 16 candidates, keeping the highest-scoring ones.
- After cand_end, the NMS unit shall remove any box that overlaps a higher-scoring box of the same class by more than iou_thr.
- iou_thr shall be sampled at cand_end and held until res_commit.
- Kept boxes shall be scaled from model coordinates to screen coordinates before being written, using the scale factors, letterbox padding and screen size written through the configuration interface.
- The fit mode, written through the configuration interface, shall select how the camera image was fitted to the model input: letterbox (whole image scaled down and padded) or crop (image scaled to fill the model input, with the edges cut off).
- In letterbox mode, the padding shall be removed from each box before scaling.
- In crop mode, the cropped-off amount shall be added back to each box after scaling, and any part of a box outside the screen shall be clipped to the screen edge.
- Configuration writes to addresses outside the NMS unit's range shall be ignored.
- Results shall only be written when res_free is HI.
- Results shall be written in descending score order, and unused entries shall be cleared.
- The NMS unit shall finish within 300 clock cycles after cand_end, not counting time spent waiting for res_free.
- res_commit shall pulse once after the last result is written.