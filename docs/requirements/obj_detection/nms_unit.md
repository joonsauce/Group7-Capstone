# NMS Unit Requirements

## Input Pins
- clk_sys: inference clock. Comes from clock source.
- rst: active-high reset. Comes from control FSM.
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

### IoU Unit

IoU (intersection over union) is the overlap area of two boxes divided by the area they cover together. The IoU unit decides whether the IoU of two boxes A and B is above iou_thr, without a divider. It uses these terms:

| Term | Meaning | Width |
| --- | --- | --- |
| Box A, box B | The two boxes, as corners {x_min, y_min, x_max, y_max} | x 11 bits, y 10 bits |
| area A, area B | Area of each box: (x_max − x_min) × (y_max − y_min) | 21 bits |
| I | Intersection: the area where A and B overlap | 21 bits |
| U | Union: the area covered by A or B or both, U = area A + area B − I | 22 bits |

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
