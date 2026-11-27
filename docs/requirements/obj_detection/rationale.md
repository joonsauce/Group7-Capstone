# Object Detection Module Design Rationale

This page explains where the suggested values and resource limits for the object detection requirements come from.

## Assumed Sizes

All calculations on this page use these sizes. They are placeholders until the model and output resolution are chosen.

| Value | Size | Why |
| --- | --- | --- |
| Box | 42 bits | Two corners: x_min and x_max at 11 bits (up to 2047, covers 1280 wide), y_min and y_max at 10 bits (up to 1023, covers 720 tall) |
| Score | 8 bits | Confidence from 0 to 1 in steps of 1/256 |
| Class index | 7 bits | Up to 128 classes; 80 for COCO-trained models |
| Candidates kept in NMS | 32 | See Number of NMS Candidates |
| Detections drawn | 16 | See Suggested Values |
| Model output | INT8 | 2 grids (10 × 10 and 20 × 20), 3 anchors per cell, 85 values per anchor |

Each box coordinate is at most 11 bits, so the box also fits a 16-bit-per-value bus as four separate values.

## Resource Budget

| Resource | Suggested limit | Calculated estimate | Biggest user |
| --- | --- | --- | --- |
| Flip-flops | 4,000 | 3,929 | Two stored result sets in the overlay renderer (1,856) |
| LUTs | 6,000 | 4,005 | Per-pixel box tests in the overlay renderer (1,040) |
| DSP slices | 10 | 6 | 4 in the box decoder, 2 in the NMS unit |
| Block RAM | 6 BRAM18 | 4 | 2 in the box decoder, 2 in the overlay renderer |

Flip-flops have the least margin, about 2% after raising the NMS candidate list from 16 to 32 (it was about 9%). This is inside the ±20% estimate error, so it must be checked at the first synthesis. If they run short, drawing 8 detections instead of 16 frees about 930, or the candidate list can go back to 16 (saving about 270).

The budget is small because inference uses most of the FPGA. For example, a YOLOv2 accelerator on an XC7Z020 used 49% of the LUTs, 70% of the block RAM and 57% of the DSP slices [1], and in a low-power object detection contest, FPGA entries using 8- or 16-bit parameters used close to 90% of the DSP slices [2].

For scale, on an XC7A35T (one of the smallest likely devices), this budget is about 10% of the flip-flops, 29% of the LUTs, 11% of the DSP slices and 6% of the block RAM [3].

The calculations below are estimates, and will be replaced with synthesis results once there is a first build. Synthesis can add registers (copying a signal that drives many loads) or remove them (unused or constant bits), so treat them as about ±20% for flip-flops and ±30% for LUTs.

## Resource Calculations

### Flip-flops

Each register costs one flip-flop per bit. Data stored in block RAM, LUTRAM or inside a DSP slice uses no fabric flip-flops.

**Box decoder: 832**

| Register | Bits | How it is counted |
| --- | --- | --- |
| Tensor position counters | 21 | value within prediction (up to 255) 8 + prediction 2 + column 5 + row 5 + grid 1 |
| Input FIFO pointers and flags | 28 | 2 pointers × 12 bits + 4 flags (FIFO data is in block RAM) |
| conf_thr sample | 8 | |
| Raw anchor values held | 40 | tx, ty, tw, th, objectness × 8 bits |
| Best class so far | 15 | highest score 8 + class index 7 |
| Lookup table outputs | 64 | 4 sigmoids × 8 + 2 exponentials × 16 |
| Box calculation | 126 | centres 2 × 19, sizes 2 × 19, corners 42, score 8 |
| Output register | 59 | box 42 + score 8 + class 7 + cand_req + cand_end |
| Configuration registers | 283 | model size 22 + grid count 2 + 3 grids × (width 7 + height 7 + stride 3) + predictions per cell 2 + 9 anchors × 20 + class count 7 + 3 modes × 2 + values per prediction 8 + bins 5 |
| Softmax accumulators | 50 | sum of exponentials 23 + weighted sum 27 |
| Softmax divider | 70 | remainder 24 + quotient 16 + divisor 23 + step counter 5 + control 2 |
| Box edge distances | 64 | 4 edges × 16 bits (distribution mode) |
| State machine | 4 | |

**NMS unit: 992**

| Register | Bits | How it is counted |
| --- | --- | --- |
| Ranked candidate list | 480 | 32 entries × (valid 1 + slot 5 + score 8 + keep 1) |
| Free-slot flags | 32 | 1 per slot |
| Box and class storage | 0 | stored in LUTRAM (would be 2,240 in flip-flops) |
| Input candidate register | 57 | box 42 + score 8 + class 7 |
| Area calculation | 42 | width 11 + height 10 + area 21 |
| iou_thr sample | 8 | |
| Pair counters | 10 | 2 × 5 bits |
| Overlap (IoU) pipeline | 185 | two boxes 84 + overlap widths 23 + overlap area 21 + union 22 + threshold product 30 + flags 5 |
| Output stage | 120 | scaled corners 42 + confidence 8 + result entry 58 + index 4 + counter 5 + strobes 3 |
| Configuration registers | 55 | 2 scale factors × 12 + padding 10 + screen size 21 |
| State machine | 3 | |

**Overlay renderer: 2,105**

| Register | Bits | How it is counted |
| --- | --- | --- |
| Result table | 1,856 | 2 sets × 16 entries × 58 bits (valid 1 + class 7 + confidence 8 + box 42) |
| Clock crossing | 10 | 2 toggles, 2 two-flop synchronizers, set selects, res_free |
| Pixel counters | 23 | x 11 + y 10 + 2 edge detectors |
| Per-line flags | 48 | 16 entries × 3 (inside box rows, on box edge rows, on label rows) |
| Video delay line | 108 | 4 stages × (RGB 24 + hs, vs, de 3) |
| Pipeline registers | 60 | winning box and label, character position, character code, glyph bit, colour select |

The result table is 51% of all flip-flops. It must be flip-flops rather than RAM because every pixel is tested against all 16 boxes at once. Drawing 8 detections instead of 16 would save 928 flip-flops.

### LUTs

LUT counts use these rules of thumb for 7-series 6-input LUTs:

| Logic | LUT cost |
| --- | --- |
| N-bit adder, subtractor or counter | about N |
| N-bit comparison (a < b) | about N / 2 |
| N-bit equality check | about N / 3 |
| M-to-1 multiplexer, per output bit | about M / 4 |
| Small lookup table (up to 64 entries), per output bit | about 1 |
| LUTRAM, 32 entries × 6 bits | 4 |

**Box decoder: 657**

| Logic | LUTs | How it is counted |
| --- | --- | --- |
| Tensor position counters | 30 | 20 bits of counters + end-of-count checks |
| FIFO pointers and full/empty | 35 | 2 × 12-bit counters + 2 compares |
| Best class tracking | 10 | 8-bit compare |
| Lookup table address select | 16 | 4:1 and 2:1 multiplexers, 8 bits each |
| Confidence threshold check | 8 | 8-bit compare |
| Box centres | 38 | 2 × 19-bit adders |
| Box corners and clamping | 88 | 4 × 11-bit adders + 4 clamp compares and multiplexers |
| Invalid box check | 22 | 2 compares |
| Anchor size select | 60 | 9:1 multiplexer on 20 bits (anchors are loaded registers, not a fixed table) |
| Configuration write decode | 30 | address compare and write enables |
| Softmax accumulators | 50 | 23-bit and 27-bit adders |
| Softmax divider | 50 | 24-bit subtractor and control |
| Edge distances to corners | 40 | distribution mode |
| Decoding mode routing | 120 | multiplexers choosing each step's input by mode |
| Whole-frame box | 20 | classification mode |
| Output control and state machine | 40 | |

**NMS unit: 1,353**

| Logic | LUTs | How it is counted |
| --- | --- | --- |
| Score compares when inserting a candidate | 256 | 32 entries × 8-bit compare |
| Shifting the ranked list | 480 | 32 entries × 15 bits |
| Free-slot finder | 16 | 32-bit priority encoder |
| Box and class storage (LUTRAM) | 96 | 70 bits, 2 copies for 2 read ports (LUTRAM is 32 deep, so 32 entries cost the same as 16) |
| Box widths for area | 21 | 11-bit and 10-bit subtractors |
| Selecting the pair being compared | 86 | 32:1 multiplexers for slots, keep bits and class check |
| Overlap corners (max and min) | 84 | 4 compares + 4 multiplexers, about 11 bits each |
| Overlap widths, union and threshold compare | 96 | 22 + 44 + 30 |
| Keep-bit clearing and loop counters | 44 | |
| Scaling to screen (offset, rounding, clamping) | 53 | the multiply itself is on a DSP slice |
| Confidence to percentage and 2 digits | 45 | shift-and-add + binary-to-BCD |
| Output scan and state machine | 56 | |
| Configuration write decode | 20 | address compare and write enables |

**Overlay renderer: 1,995**

| Logic | LUTs | How it is counted |
| --- | --- | --- |
| Per-pixel x tests | 1,040 | 16 boxes × (5 compares + 3 edge-offset adders) |
| Selecting the result set being drawn | 370 | 2:1 multiplexer on fields read in parallel, 16 × 23 bits |
| Per-line y tests | 280 | one entry at a time during blanking, 32:1 multiplexer on 35 bits |
| Result table write decode | 32 | 2 sets × 16 entries |
| Choosing which box and label are drawn | 140 | 2 priority encoders + 16:1 multiplexer on 30 bits |
| Label character position and glyph bit | 30 | |
| Class colour and final colour select | 48 | 24-bit palette + 24-bit 4:1 multiplexer |
| Pixel counters, clock crossing and control | 45 | |
| Configuration write decode | 10 | class-name RAM write enable |

The per-pixel x tests grow directly with the number of detections. Drawing 8 detections instead of 16 would save about 700 LUTs.

### DSP slices

Each DSP slice has a 25 × 18 multiplier [3], so a multiply fits in one slice if one operand is at most 25 bits and the other at most 18 bits.

| Submodule | Multiply | Operand widths | DSP |
| --- | --- | --- | --- |
| Box decoder | objectness × class probability | 8 × 8 | 1 |
| Box decoder | e^tw × anchor width | 16 × 10 | 1 |
| Box decoder | e^th × anchor height | 16 × 10 | 1 |
| Box decoder | bin index × exponential (softmax weighted sum) | 4 × 16 | 1 |
| NMS unit | box area, then overlap area, then screen scaling (shared, since they never run at the same time) | 11 × 10, 11 × 12 | 1 |
| NMS unit | IoU threshold × union | 22 × 8 | 1 |
| Overlay renderer | none | | 0 |
| **Total** | | | **6** |

The 8 × 8 confidence multiply could instead be built from about 40 LUTs if DSP slices become scarce.

### Block RAM

7-series block RAMs are 36 Kb and can each be used as two independent 18 Kb blocks (BRAM18) [3]. One BRAM18 holds 18,432 bits.

| Submodule | Memory | Size | BRAM18 |
| --- | --- | --- | --- |
| Box decoder | Input FIFO | 2,048 × 8 = 16,384 bits | 1 |
| Box decoder | Offset, size and score tables | 256 × 8 + 256 × 16 + 256 × 8 = 8,192 bits | 1 |
| Overlay renderer | Character shapes | 96 characters × 16 rows × 8 bits = 12,288 bits | 1 |
| Overlay renderer | Class names (written at startup) | 80 classes × 16 characters × 7 bits = 8,960 bits | 1 |
| **Total** | | | **4** |

Supporting several decoding modes adds a softmax unit (accumulators, a divider and one DSP slice) and mode routing to the box decoder: about 200 flip-flops and 280 LUTs, included above. Because settings are loaded at startup, the lookup tables and class names are writable RAMs rather than ROMs; this uses the same block RAM, and adds about 320 flip-flops of configuration registers and 100 LUTs of write logic, already included above. Class names use 16 characters because several COCO names are longer than 12 (for example, "baseball glove" is 14). Both box decoder memories could move out of block RAM if needed: the FIFO rarely fills, since the decoder produces at most one candidate every 85 cycles, so a 16-entry LUTRAM FIFO may be enough, and the two lookup tables would take about 120 LUTs.

## Suggested Values

| Value | Suggestion | Reason |
| --- | --- | --- |
| Candidates kept in NMS | 32 | See Number of NMS Candidates below |
| Maximum detections drawn per frame | 16 | Set by the overlay renderer's flip-flop budget (its result tables are the largest flip-flop user). Also the default in MathWorks' FPGA YOLO post-processing block [4] |
| Confidence threshold | 0.5 | Same block's default [4] |
| IoU threshold | 0.5 | Same block's default [4] |

### Number of NMS Candidates

The candidate list holds boxes before suppression, so it must be big enough for the duplicates, not just for the objects. YOLO usually gives several overlapping boxes above the confidence threshold for each object, from neighbouring cells, anchors and grids. At about 3 boxes per object, a 16-entry list holds only about 5 objects, and a lower-scoring 6th object is dropped before suppression ever sees it. COCO images average 7.7 labelled objects [7], so busy scenes would lose real objects at 16.

After suppression, only distinct objects remain, so 16 is still enough for the boxes that are drawn.

| Candidates | Ranked list flip-flops | Module flip-flops (limit 4,000) | NMS LUTs | Worst-case NMS cycles (L = 4) |
| --- | --- | --- | --- | --- |
| 16 | 240 | 3,655 | 910 | 210 |
| 32 | 512 | 3,929 | 1,353 | 666 |
| 64 | 1,088 | about 4,510 (over) | about 2,360 | 2,346 |

Ranked list flip-flops include the free-slot flags. Box and class storage stays in LUTRAM at every size.

- **Fewer than 32:** busy scenes lose real objects before suppression, as above.
- **More than 32:** 64 entries go over the flip-flop limit. The insertion sorter also sends each new candidate to every entry in one clock cycle, so the timing gets harder as the list grows (see the NMS unit's Selected Approach).
- **Time is not the limit:** even 2,346 cycles is about 23 µs at 100 MHz, against a 33 ms frame at 30 fps.
- **To confirm:** run the chosen model on sample frames in the model compiler and count the candidates above the confidence threshold per frame. If the 99th percentile is above 32, revisit this value.

## Clocks

The pixel clock depends on the output resolution:

| Output mode | Pixel clock |
| --- | --- |
| 640×480 at 60 Hz | 25.175 MHz [5] |
| 1280×720 at 60 Hz | 74.25 MHz [6] |

Designing for 74.25 MHz covers both.

## Known Limitation

Inference is slower than the display, so boxes trail moving objects by a few frames. Tracking with motion prediction could fix this later.

## References

[1] H. Kim and T.-K. Kim, "Design and implementation of a YOLOv2 accelerator on a Zynq-7000 FPGA," *Sensors*, vol. 25, no. 20, Art. no. 6359, Oct. 2025, doi: 10.3390/s25206359.

[2] X. Xu et al., "DAC-SDC low power object detection challenge for UAV applications," *IEEE Trans. Pattern Anal. Mach. Intell.*, vol. 43, no. 2, pp. 392–403, Feb. 2021, doi: 10.1109/TPAMI.2019.2932429.

[3] Xilinx, Inc., "7 Series FPGAs Data Sheet: Overview," DS180 (v2.6.1), Sep. 8, 2020. [Online]. Available: https://docs.amd.com/v/u/en-US/ds180_7Series_Overview

[4] The MathWorks, Inc., "YOLO Postprocessing," Vision HDL Toolbox Documentation, R2026b. Accessed: Oct. 16, 2026. [Online]. Available: https://www.mathworks.com/help/visionhdl/ref/yolopostprocessing.html

[5] S. A. Edwards, "Video," lecture slides, CSEE W4840, Columbia Univ., New York, NY, USA, Spring 2013. Accessed: Oct. 16, 2026. [Online]. Available: https://www.cs.columbia.edu/~sedwards/classes/2013/4840/video.pdf

[6] BlackBerry QNX, "Setting timing parameters," in *OpenWF Configuration Developer's Guide*, Graphics and Screen 4.0, QNX OS 8.0. Accessed: Oct. 16, 2026. [Online]. Available: https://qnx.com/developers/docs/8.0/com.qnx.doc.screen.wfdcfg/topic/manual/cwfdcfg_timing.html

[7] M. Danielczuk et al., "Segmenting unknown 3D objects from real depth images using Mask R-CNN trained on synthetic data," in *Proc. IEEE Int. Conf. Robot. Autom. (ICRA)*, Montreal, QC, Canada, May 2019. [Online]. Available: https://arxiv.org/abs/1809.05825
