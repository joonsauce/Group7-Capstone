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
- The NMS unit shall store up to 16 candidates, keeping the highest-scoring ones. 16 is the default maximum detections per frame of MathWorks' FPGA YOLO post-processing block; see [Design Rationale](rationale.md#suggested-values).
- Candidates shall be sorted as they arrive, using an insertion-based top-K sorter: each new candidate is compared with every stored entry and inserted in descending score order, and the lowest-scoring entry is dropped when the list is full. See Selected Approach.
- After cand_end, the NMS unit shall remove any box that overlaps a higher-scoring box of the same class by more than iou_thr.
- iou_thr shall be sampled at cand_end and held until res_commit.
- Kept boxes shall be scaled from model coordinates to screen coordinates before being written, using the scale factors, letterbox padding and screen size written through the configuration interface.
- The fit mode, written through the configuration interface, shall select how the camera image was fitted to the model input: letterbox (whole image scaled down and padded) or crop (image scaled to fill the model input, with the edges cut off).
- In letterbox mode, the padding shall be removed from each box before scaling.
- In crop mode, the cropped-off amount shall be added back to each box after scaling, and any part of a box outside the screen shall be clipped to the screen edge.
- Configuration writes to addresses outside the NMS unit's range shall be ignored.
- Results shall only be written when res_free is HI.
- Results shall be written in descending score order, and unused entries shall be cleared.
- The NMS unit shall finish within 300 clock cycles after cand_end, not counting time spent waiting for res_free. See Latency Budget.
- res_commit shall pulse once after the last result is written.

## Selected Approach

**Insertion top-K sorter [1].** Each stored entry has its own comparator. A new candidate is compared with every entry at once and inserted in score order, and the lowest entry drops off the end.

- It sorts while the box decoder is still producing candidates, so the list is already sorted at cand_end.
- When more candidates arrive than there are entries, the highest-scoring ones are kept with no extra logic.
- It is simple to design and verify.
- The cost is scalability: every new candidate is sent to all entries at once, which limits timing if the number of entries grows. This is acceptable at 16 entries.

## Implementation

The NMS unit is built as four blocks.

1. **Top-K sorter.** 16 entries, each holding a box, score and class with its own score comparator. A new candidate is compared with all entries in the same clock cycle. Entries with a lower score shift down by one, the candidate takes the freed position, and the last entry is dropped.
2. **IoU unit.** Decides whether two boxes overlap by more than iou_thr, with no divider. See IoU Unit below.
3. **Suppression engine.** After cand_end, steps through the sorted list from the highest score down. Each box is compared with every kept box of the same class that scores higher, and is removed if the IoU unit reports an overlap above iou_thr.
4. **Output stage.** Steps through the kept boxes in descending score order. For each one, it converts the box from model coordinates to screen coordinates, using the scale factors, padding and fit mode from configuration, and writes it to the overlay renderer when res_free is HI. It then clears unused entries and pulses res_commit. The scaling multiply uses the IoU unit's area multiplier, since the two never run at the same time.

- The blocks shall be built in this order, each with its own testbench, using the model compiler's reference outputs as test inputs.

### IoU Unit

The IoU unit takes two boxes as corners {x_min, y_min, x_max, y_max}, with x values 11 bits and y values 10 bits. It is pipelined in four stages and accepts one pair of boxes per clock cycle.

1. **Overlap edges.** ix_min = max(x_min of both boxes), ix_max = min(x_max), and the same for y. Overlap width = ix_max − ix_min and height = iy_max − iy_min, each set to 0 if negative (the boxes do not overlap).
2. **Overlap area.** I = width × height (21 bits).
3. **Union.** U = area A + area B − I (22 bits). Each box's area is calculated once, when it is stored in the top-K sorter, using the same multiplier, so it is not recalculated for every pair.
4. **Threshold compare.** iou_thr is an 8-bit fraction, so the threshold is iou_thr / 256. Instead of dividing I by U, the unit compares I × 256 (a shift by 8 bits) with iou_thr × U (30 bits). It outputs overlap = 1 when I × 256 > iou_thr × U.

- The two multiplies use DSP slices: overlap area 11 × 10 bits, and iou_thr × union 8 × 22 bits.
- The compare is exact: I / U > iou_thr / 256 is the same test as I × 256 > iou_thr × U, because U is never 0 for a valid box.
- The suppression engine only sends pairs of the same class, so the IoU unit does not check classes.

## References

[1] C. E. Leiserson, "Systolic priority queues," in *Proc. Caltech Conf. Very Large Scale Integr.*, Pasadena, CA, USA, Jan. 1979.
