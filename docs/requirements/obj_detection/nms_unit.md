# NMS Unit Requirements

## Input Pins
- clk: inference clock (maximum 100 MHz). Comes from clock source.
- rst: active-high reset. Comes from control FSM.
- iou_thr\[7:0]: IoU threshold, 8 bits wide. Comes from control FSM.
- cand_req: candidate is valid. Comes from box decoder.
- cand_box\[41:0]: candidate box corners {x_min, y_min, x_max, y_max}, 42 bits wide (11 + 10 + 11 + 10). Comes from box decoder.
- cand_score\[7:0]: candidate confidence score, 8 bits wide. Comes from box decoder.
- cand_cls\[6:0]: candidate class index, 7 bits wide (up to 128 classes). Comes from box decoder.
- cand_end: HI after the last candidate of a tensor. Comes from box decoder.
- res_free: the overlay renderer is ready for new results. Comes from overlay renderer.

## Output Pins
- cand_ack: candidate accepted. Connects to box decoder.
- res_wr: result write enable. Connects to overlay renderer.
- res_idx\[3:0]: result entry index, 4 bits wide (16 entries). Connects to overlay renderer.
- res_data\[57:0]: result entry {valid, class, confidence, box}, 58 bits wide (1 + 7 + 8 + 42). Connects to overlay renderer.
- res_commit: all results for this tensor have been written. Connects to overlay renderer.

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, cand_ack shall be 0.
- When rst asserts, res_wr shall be 0.
- When rst asserts, res_idx and res_data shall be 0.
- When rst asserts, res_commit shall be 0.
- When rst asserts, the stored candidate list shall be empty.

## Details
- The NMS unit shall store up to 16 candidates, keeping the highest-scoring ones.
- After cand_end, the NMS unit shall remove any box that overlaps a higher-scoring box of the same class by more than iou_thr.
- iou_thr shall be sampled at cand_end and held until res_commit.
- Kept boxes shall be scaled from model coordinates to screen coordinates before being written.
- Results shall only be written when res_free is HI.
- Results shall be written in descending score order, and unused entries shall be cleared.
- The NMS unit shall finish within 300 clock cycles after cand_end, not counting time spent waiting for res_free.
- res_commit shall pulse once after the last result is written.