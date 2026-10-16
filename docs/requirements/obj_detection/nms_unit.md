# NMS Unit Requirements

## Input Pins
- clk: inference clock (maximum x Hz frequency). Comes from clock source.
- rst: active-high reset. Comes from control FSM.
- iou_thr\[7:0]: IoU threshold, 8 bits wide. Comes from control FSM.
- cand_req: candidate is valid. Comes from box decoder.
- cand_box\[B:0]: candidate box corners, B bits wide. Comes from box decoder.
- cand_score\[7:0]: candidate confidence score, 8 bits wide. Comes from box decoder.
- cand_cls\[K:0]: candidate class index, K bits wide. Comes from box decoder.
- cand_end: HI after the last candidate of a tensor. Comes from box decoder.
- res_free: the overlay renderer is ready for new results. Comes from overlay renderer.

## Output Pins
- cand_ack: candidate accepted. Connects to box decoder.
- res_wr: result write enable. Connects to overlay renderer.
- res_idx\[N:0]: result entry index, N bits wide. Connects to overlay renderer.
- res_data\[R:0]: result entry (box, score and class), R bits wide. Connects to overlay renderer.
- res_commit: all results for this tensor have been written. Connects to overlay renderer.

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, cand_ack shall be 0.
- When rst asserts, res_wr shall be 0.
- When rst asserts, res_idx and res_data shall be 0.
- When rst asserts, res_commit shall be 0.
- When rst asserts, the stored candidate list shall be empty.

## Details
- The NMS unit shall store up to x candidates, keeping the highest-scoring ones.
- After cand_end, the NMS unit shall remove any box that overlaps a higher-scoring box of the same class by more than iou_thr.
- iou_thr shall be sampled at cand_end and held until res_commit.
- Kept boxes shall be scaled from model coordinates to screen coordinates before being written.
- Results shall only be written when res_free is HI.
- Results shall be written in descending score order, and unused entries shall be cleared.
- The NMS unit shall finish within x clock cycles after cand_end.
- res_commit shall pulse once after the last result is written.