# Box Decoder Requirements

## Input Pins
- clk: inference clock (maximum 100 MHz). Comes from clock source.
- rst: active-high reset. Comes from control FSM.
- conf_thr\[7:0]: confidence threshold, 8 bits wide. Comes from control FSM.
- tns_req: tensor value is valid. Comes from inference output buffer.
- tns_data\[7:0]: one INT8 tensor value, 8 bits wide. Comes from inference output buffer.
- tns_last: HI with the last value of the tensor. Comes from inference output buffer.
- cand_ack: candidate accepted. Comes from NMS unit.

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

## Details
- The box decoder shall accept one tensor value per clk cycle.
- For each anchor, the box decoder shall output a box, a confidence score and the most likely class.
- Sigmoid and exponential functions shall be implemented as lookup tables stored in block RAM.
- Candidates with a confidence score below conf_thr shall be discarded.
- conf_thr shall be sampled at the start of each tensor and held until the tensor is finished.
- cand_box, cand_score and cand_cls shall stay constant while cand_req is HI and cand_ack is 0.
- cand_end shall be sent once after the last value of each tensor, even if no candidates were found.