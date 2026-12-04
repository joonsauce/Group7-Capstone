# NMS Unit Requirements

## Input Pins
All pins are synchronous to clk_sys except rst.

- clk_sys: inference clock. Comes from clock source.
- rst: active-high reset. Comes from control FSM.
- iou_thr[7:0]: IoU threshold, unsigned Q0.8 (threshold = iou_thr / 256). Comes from config.
- cand_req: candidate is valid. Comes from box decoder.
- cand_box[41:0]: candidate box corners in model pixels, {x_min[10:0], y_min[9:0], x_max[10:0], y_max[9:0]}. See [Bus Formats](#bus-formats). Comes from box decoder.
- cand_score[7:0]: candidate confidence score, unsigned Q0.8. Comes from box decoder.
- cand_cls[6:0]: candidate class index, 0 – 127. Comes from box decoder.
- cand_end: HI after the last candidate of a tensor. Comes from box decoder.
- res_free: the overlay renderer is ready for new results. Comes from overlay renderer.
- cfg_wr: configuration write enable, HI for one clk_sys cycle per value. Comes from configuration loader.
- cfg_addr[15:0]: configuration word address (see the [Configuration Map](config_map.md)). Comes from configuration loader.
- cfg_data[15:0]: configuration value. A field narrower than 16 bits uses the low bits. Comes from configuration loader.
- cfg_done: HI once every setting has been loaded. Comes from configuration loader.

## Output Pins
- cand_ack: candidate accepted. Connects to box decoder.
- res_wr: result write enable. Connects to overlay renderer.
- res_idx[3:0]: result entry index, 0 – 15. Entry 0 is the highest-scoring box. Connects to overlay renderer.
- res_data[57:0]: result entry {valid, class[6:0], confidence[7:0], box[41:0]}, with the box in screen pixels. See [Bus Formats](#bus-formats). Connects to overlay renderer.
- res_commit: all results for this tensor have been written. Connects to overlay renderer.

## Bus Formats

Fields are packed most significant first, in the order listed.

**cand_box[41:0]** (model pixels) and the box field of **res_data** (screen pixels):

| Bits | Field | Width | Range |
| --- | --- | --- | --- |
| [41:31] | x_min | 11 | 0 – 2047 |
| [30:21] | y_min | 10 | 0 – 1023 |
| [20:10] | x_max | 11 | 0 – 2047 |
| [9:0] | y_max | 10 | 0 – 1023 |

**res_data[57:0]:**

| Bits | Field | Width | Format |
| --- | --- | --- | --- |
| [57] | valid | 1 | 1 = entry holds a box, 0 = unused entry (cleared) |
| [56:50] | class | 7 | Class index, 0 – 127 |
| [49:42] | confidence | 8 | Unsigned Q0.8, copied from cand_score |
| [41:0] | box | 42 | As cand_box, in screen pixels |

## Reset Behavior
- The rst shall be asynchronous from the clk.
- When rst asserts, cand_ack shall be 0.
- When rst asserts, res_wr shall be 0.
- When rst asserts, res_idx and res_data shall be 0.
- When rst asserts, res_commit shall be 0.
- When rst asserts, the stored candidate list shall be empty.
- When rst asserts, all configuration registers shall be cleared, and the settings shall be reloaded before the next tensor.

## Details
- The NMS unit shall store up to 32 candidates, keeping the highest-scoring ones. 32 leaves room for the duplicate boxes YOLO produces for each object before suppression; see [Number of NMS Candidates](rationale.md#number-of-nms-candidates).
- Candidates shall be sorted as they arrive, using an insertion-based top-K sorter: each new candidate is compared with every stored entry and inserted in descending score order, and the lowest-scoring entry is dropped when the list is full. See Selected Approach.
- After cand_end, the NMS unit shall remove any box that overlaps a higher-scoring box of the same class by more than iou_thr.
- iou_thr shall be sampled at cand_end and held until res_commit.
- Kept boxes shall be scaled from model coordinates to screen coordinates before being written, using the scale factors, letterbox padding and screen size written through the configuration interface.
- The fit mode, written through the configuration interface, shall select how the camera image was fitted to the model input: letterbox (whole image scaled down and padded) or crop (image scaled to fill the model input, with the edges cut off).
- In letterbox mode, the padding shall be removed from each box before scaling.
- In crop mode, the cropped-off amount shall be added back to each box after scaling, and any part of a box outside the screen shall be clipped to the screen edge.
- Configuration writes to addresses outside the NMS unit's range shall be ignored.
- Results shall only be written when res_free is HI.
- Results shall be written in descending score order, up to 16 entries (the overlay renderer's limit). Kept boxes after the 16th shall be dropped, and unused entries shall be cleared.
- The NMS unit shall finish within 800 clock cycles after cand_end, not counting time spent waiting for res_free. See [Latency Budget](#latency-budget).
- res_commit shall pulse once after the last result is written.

## Selected Approach

**Insertion top-K sorter [1].** Each stored entry has its own comparator. A new candidate is compared with every entry at once and inserted in score order, and the lowest entry drops off the end.

- It sorts while the box decoder is still producing candidates, so the list is already sorted at cand_end.
- When more candidates arrive than there are entries, the highest-scoring ones are kept with no extra logic.
- It is simple to design and verify.
- The cost is scalability: every new candidate is sent to all entries at once, which limits timing if the number of entries grows. This is acceptable at 32 entries, and is one reason the list should not grow much past that.

## Implementation

The NMS unit is built as four blocks.

1. **Top-K sorter.** 32 entries, each holding a box, score and class with its own score comparator. A new candidate is compared with all entries in the same clock cycle. Entries with a lower score shift down by one, the candidate takes the freed position, and the last entry is dropped.
2. **IoU unit.** Decides whether two boxes overlap by more than iou_thr, with no divider. See IoU Unit below.
3. **Suppression engine.** After cand_end, steps through the sorted list from the highest score down. Each box is compared with every kept box of the same class that scores higher, and is removed if the IoU unit reports an overlap above iou_thr.
4. **Output stage.** Steps through the kept boxes in descending score order. For each one, it converts the box from model coordinates to screen coordinates, using the scale factors, padding and fit mode from configuration, and writes it to the overlay renderer when res_free is HI. It then clears unused entries and pulses res_commit. The scaling multiply uses the IoU unit's area multiplier, since the two never run at the same time.

- The blocks shall be built in this order, each with its own testbench, using the model compiler's reference outputs as test inputs.

### Block Interfaces

All block signals are on clk_sys. "Rank" is a position in the sorted list (0 = highest score). "Slot" is the location of a candidate's box and class in LUTRAM, so the sorter only shifts the 15-bit rank entries, not the 70-bit box data.

**1. Top-K sorter**

| Signal | Dir | Width | From / to | Meaning |
| --- | --- | --- | --- | --- |
| cand_req, cand_box, cand_score, cand_cls | in | 1, 42, 8, 7 | Module pins | Incoming candidate |
| cand_ack | out | 1 | Module pin | Candidate stored |
| sort_clr | in | 1 | Output stage | Empty the list after res_commit |
| cand_cnt | out | 6 | Suppression, output stage | Number of stored candidates, 0 – 32 |
| rd_rank_a, rd_rank_b | in | 5, 5 | Suppression / output stage | Two read ports, addressed by rank |
| box_a, box_b | out | 42, 42 | IoU unit, output stage | Box corners at each rank |
| area_a, area_b | out | 21, 21 | IoU unit | Box area, calculated once when stored |
| cls_a, cls_b | out | 7, 7 | Suppression | Class at each rank |
| score_a | out | 8 | Output stage | Score at rank a |
| keep_a, keep_b | out | 1, 1 | Suppression, output stage | Keep bit at each rank |
| kill_we, kill_rank | in | 1, 5 | Suppression | Clear the keep bit at kill_rank |

Storage: rank list 32 × (valid 1 + slot 5 + score 8 + keep 1) = 480 flip-flops; box, class and area in LUTRAM, 32 × 70 bits (box 42 + class 7 + area 21), two copies for the two read ports. The area multiply (11 × 10 → 21 bits) uses the shared multiplier.

**2. IoU unit**

| Signal | Dir | Width | From / to | Meaning |
| --- | --- | --- | --- | --- |
| pair_vld | in | 1 | Suppression | A pair is presented this cycle |
| box_a, box_b | in | 42, 42 | Top-K sorter | The two boxes |
| area_a, area_b | in | 21, 21 | Top-K sorter | Their areas |
| iou_thr_s | in | 8 | Suppression | Sampled iou_thr, Q0.8 |
| ovl_vld | out | 1 | Suppression | pair_vld delayed by L cycles |
| overlap | out | 1 | Suppression | 1 when I × 256 > iou_thr_s × U |

**3. Suppression engine**

| Signal | Dir | Width | From / to | Meaning |
| --- | --- | --- | --- | --- |
| cand_end | in | 1 | Module pin | Start suppression |
| iou_thr | in | 8 | Module pin | Sampled into iou_thr_s at cand_end |
| cand_cnt | in | 6 | Top-K sorter | Number of boxes to process |
| rd_rank_a | out | 5 | Top-K sorter | i: the box being tested |
| rd_rank_b | out | 5 | Top-K sorter | j: a higher-scoring box, j < i |
| cls_a, cls_b, keep_b | in | 7, 7, 1 | Top-K sorter | Only same-class pairs where j is still kept are sent |
| pair_vld | out | 1 | IoU unit | Pair is valid |
| iou_thr_s | out | 8 | IoU unit | Held from cand_end until res_commit |
| ovl_vld, overlap | in | 1, 1 | IoU unit | Overlap result |
| kill_we, kill_rank | out | 1, 5 | Top-K sorter | Remove box i |
| sup_done | out | 1 | Output stage | All pairs checked |

Pair counters i and j are 5 bits each. The class check is a 7-bit equality compare.

**4. Output stage**

| Signal | Dir | Width | From / to | Meaning |
| --- | --- | --- | --- | --- |
| sup_done | in | 1 | Suppression | Start writing results |
| cand_cnt | in | 6 | Top-K sorter | Number of ranks to check |
| rd_rank_a | out | 5 | Top-K sorter | Shared with suppression (they never run at the same time) |
| box_a, cls_a, score_a, keep_a | in | 42, 7, 8, 1 | Top-K sorter | Entry at the current rank |
| cfg_wr, cfg_addr, cfg_data | in | 1, 16, 16 | Module pins | Writes to 0x0400 – 0x040F (cfg_addr[15:4] = 0x040) |
| res_free | in | 1 | Module pin | Wait while LO |
| res_wr, res_idx, res_data | out | 1, 4, 58 | Module pins | One result entry |
| res_commit | out | 1 | Module pin | Pulse after the last entry |
| sort_clr | out | 1 | Top-K sorter | Empty the list for the next tensor |

Configuration registers (from the [Configuration Map](config_map.md)): FIT_MODE 1, SCALE_X 12 (Q4.8), SCALE_Y 12, PAD_X 10, PAD_Y 10, SCREEN_W 11, SCREEN_H 10, for 66 bits. Counters: rank 5 bits, written-entry count 5 bits (0 – 16).

Scaling datapath, per corner, using the shared multiplier:

| Step | Letterbox x | Letterbox y | Crop x | Crop y |
| --- | --- | --- | --- | --- |
| Input corner | 11 | 10 | 11 | 10 |
| Remove padding (x − PAD), clamp below at 0 | 12 signed → 11 | 11 signed → 10 | – | – |
| × SCALE (12 bits, Q4.8) | 23 | 22 | 23 | 22 |
| >> 8 | 15 | 14 | 15 | 14 |
| + PAD (crop only) | – | – | 16 | 15 |
| Clamp to SCREEN_W − 1 / SCREEN_H − 1 | 11 | 10 | 11 | 10 |

The largest multiply is 11 × 12 bits, which fits one DSP slice.

### IoU Unit

IoU (intersection over union) is the overlap area of two boxes divided by the area they cover together. The IoU unit decides whether the IoU of two boxes A and B is above iou_thr, without a divider. It uses these terms:

| Term | Meaning | Width |
| --- | --- | --- |
| Box A, box B | The two boxes, as corners {x_min, y_min, x_max, y_max} | x 11 bits, y 10 bits |
| area A, area B | Area of each box: (x_max − x_min) × (y_max − y_min) | 21 bits |
| ix_min, ix_max / iy_min, iy_max | Corners of the overlap rectangle | 11 bits / 10 bits |
| overlap width / height | ix_max − ix_min, iy_max − iy_min, before the clamp at 0 | 12 / 11 bits signed, then 11 / 10 bits |
| I | Intersection: the area where A and B overlap | 21 bits |
| U | Union: the area covered by A or B or both, U = area A + area B − I | 22 bits |
| I × 256 | Left side of the threshold compare | 29 bits |
| iou_thr × U | Right side of the threshold compare | 30 bits |

The logic, in order:

1. **Overlap rectangle.** ix_min = max(A.x_min, B.x_min) and ix_max = min(A.x_max, B.x_max), and the same for y. Overlap width = ix_max − ix_min and height = iy_max − iy_min, each set to 0 if negative (the boxes do not overlap).
2. **Intersection.** I = overlap width × overlap height.
3. **Union.** U = area A + area B − I. Each box's area is calculated once, when the box is stored in the top-K sorter, so it is not recalculated for every pair.
4. **Threshold compare.** iou_thr is an 8-bit fraction, so the threshold is iou_thr / 256. Instead of dividing I by U, the unit compares I × 256 (a shift by 8 bits) with iou_thr × U (30 bits), and outputs overlap = 1 when I × 256 > iou_thr × U. This is exact: I / U > iou_thr / 256 is the same test, because U is never 0 for a valid box.

- The IoU unit shall accept one pair of boxes per clock cycle.
- The logic is combinational. It may be split by pipeline registers to meet timing, with a latency L of at most 4 clock cycles, set once the clock frequency is known. The path contains two multiplies in series (11 × 10 bits for I, and 8 × 22 bits for iou_thr × U) plus several adders and compares, which may not fit in one clock period.
- The suppression engine only sends pairs of the same class, so the IoU unit does not check classes.

### Latency Budget

The time from cand_end to res_commit, for K = 32 stored candidates and an IoU latency of L clock cycles:

| Step | Cycles | Why |
| --- | --- | --- |
| Suppression | K(K − 1)/2 + K × L | The box in position i (counting from 0) is compared with up to i boxes above it, at one pair per cycle: at most 0 + 1 + … + 31 = 496 pairs. Each box then waits L cycles for its last IoU result before its keep or remove decision is known |
| Output stage | K | One entry checked per cycle; up to 16 kept boxes are scaled and written |
| Control | about 10 | Starting and ending each step |

| IoU latency | Total |
| --- | --- |
| L = 1 (combinational) | 496 + 32 + 32 + 10 = 570 cycles |
| L = 4 (fully pipelined) | 496 + 128 + 32 + 10 = 666 cycles |

- The 800 cycle limit covers the worst case, L = 4, with about 130 cycles of margin.
- At a 100 MHz clock, 800 cycles is 8 µs, while one frame at 30 fps is about 33 ms.
- The limit does not include time spent waiting for res_free, which depends on the overlay renderer.

## References

[1] C. E. Leiserson, "Systolic priority queues," in *Proc. Caltech Conf. Very Large Scale Integr.*, Pasadena, CA, USA, Jan. 1979.
