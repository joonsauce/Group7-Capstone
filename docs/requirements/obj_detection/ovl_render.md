# Overlay Renderer Requirements

## Input Pins
- clk_sys: inference clock. Comes from clock source.
- clk_pix: pixel clock of the video output, up to 74.25 MHz. Comes from clock source.
- rst: active-high reset. Comes from top level.
- res_wr: result write enable (clk_sys). Comes from NMS unit.
- res_idx[3:0]: result entry index, 0 – 15 (clk_sys). Entry 0 is the highest-scoring box. Comes from NMS unit.
- res_data[57:0]: result entry {valid, class[6:0], confidence[7:0], box[41:0]}, box in screen pixels (clk_sys). See [Bus Formats](#bus-formats). Comes from NMS unit.
- res_commit: all results for this tensor have been written (clk_sys). Comes from NMS unit.
- cfg_wr: configuration write enable, HI for one clk_sys cycle per value. Comes from configuration loader.
- cfg_addr[15:0]: configuration word address (clk_sys; see the [Configuration Map](config_map.md)). Comes from configuration loader.
- cfg_data[15:0]: configuration value (clk_sys). Only cfg_data[6:0] (7-bit ASCII) is used. Comes from configuration loader.
- cfg_done: HI once every setting has been loaded (clk_sys). Comes from configuration loader.
- vid_in_rgb[23:0]: input pixel, RGB888 (clk_pix). Comes from video output.
- vid_in_hs: input horizontal sync (clk_pix). Comes from video output.
- vid_in_vs: input vertical sync (clk_pix). Comes from video output.
- vid_in_de: input data enable, HI during visible pixels (clk_pix). Comes from video output.

## Output Pins
- res_free: ready for new results (clk_sys). Connects to NMS unit.
- vid_out_rgb[23:0]: output pixel, RGB888 (clk_pix). Connects to video output.
- vid_out_hs: output horizontal sync (clk_pix). Connects to video output.
- vid_out_vs: output vertical sync (clk_pix). Connects to video output.
- vid_out_de: output data enable (clk_pix). Connects to video output.

## Bus Formats

**res_data[57:0]**, as written by the NMS unit:

| Bits | Field | Width | Format |
| --- | --- | --- | --- |
| [57] | valid | 1 | 1 = draw this entry |
| [56:50] | class | 7 | Class index, 0 – 127 |
| [49:42] | confidence | 8 | Unsigned Q0.8 |
| [41:31] | x_min | 11 | Screen pixels, 0 – 2047 |
| [30:21] | y_min | 10 | Screen pixels, 0 – 1023 |
| [20:10] | x_max | 11 | Screen pixels |
| [9:0] | y_max | 10 | Screen pixels |

**vid_in_rgb[23:0] / vid_out_rgb[23:0]:** {R[7:0], G[7:0], B[7:0]}, so R is [23:16], G is [15:8] and B is [7:0].

## Reset Behavior
- The rst shall be asynchronous from both clocks.
- When rst asserts, res_free shall be 1.
- When rst asserts, vid_out_rgb shall be 0.
- When rst asserts, vid_out_hs, vid_out_vs and vid_out_de shall be 0.
- When rst asserts, all stored results shall be cleared, so no boxes are drawn.

## Details
- The overlay renderer shall store two sets of results: one being drawn and one being written.
- New results shall only be shown starting at the next frame, so a frame never mixes old and new results.
- The overlay renderer shall draw a box outline around each detection, in a colour based on its class.
- The overlay renderer shall draw a label above each box showing the class name and confidence score.
- Character shapes shall be stored in a ROM in block RAM, since the font does not change between models.
- Class names shall be stored in a RAM in block RAM, written through the configuration interface on clk_inf and read on clk_pix.
- Configuration writes to addresses outside the class-name range shall be ignored.
- The overlay renderer shall draw directly on the incoming video, with no frame buffer.
- Box outlines shall be drawn with per-pixel comparators: the current pixel position is compared with the edges of each of the 16 stored boxes. See Selected Approach.
- The overlay renderer shall use the incoming sync signals for timing, so it works with any video resolution.
- All video signals shall be delayed by a fixed 4 clk_pix cycles.
- Pixels outside the visible area (vid_in_de = 0) shall pass through unchanged.
- In classification mode, the single result covers the whole frame, so its label shall be drawn inside the top-left corner of the frame.

## Selected Approach

**Per-pixel comparators [1].** For every pixel, the current position is compared with the edges of each stored box, and the pixel is replaced with the box colour if it lies on an outline.

- It needs no frame memory, because pixels are processed as they stream past.
- It adds only a fixed pipeline delay.
- It is simple to design and verify.
- The cost is one set of comparators per box, which stays small with at most 16 boxes.

## Implementation

The overlay renderer is built as six blocks.

1. **Result tables.** Two tables of 16 results. The NMS unit writes one on clk_sys while the other is read for drawing on clk_pix.
2. **Frame sync.** After res_commit, the tables swap at the next vertical sync, so the swap never happens in the middle of a frame. res_free is LO between res_commit and the swap.
3. **Position counters.** Count the current pixel column and row from vid_in_hs, vid_in_vs and vid_in_de.
4. **Box comparators.** One set of comparators per stored box. A pixel is on a box outline if it lies on one of the box's four edges, within the outline thickness. If several boxes match, the highest-scoring one is drawn.
5. **Label renderer.** For each box, finds which character cell the pixel is in, reads the character from the class-name RAM or the confidence digits, and reads that character's pixels from the font ROM.
6. **Output stage.** Chooses between the label pixel, the box colour and the incoming video pixel, and delays the sync signals to match, giving the fixed 4 clk_pix cycle delay.

- Signals that cross between clk_sys and clk_pix (res_commit and the table swap) shall be synchronized.
- The blocks shall be built in this order, each with its own testbench.

### Parameters

| Name | Value | Width | Meaning |
| --- | --- | --- | --- |
| N_BOX | 16 | – | Number of result entries |
| OUTLINE_T | 2 (proposed) | 2 | Outline thickness, pixels |
| GLYPH_W × GLYPH_H | 8 × 16 | – | Character cell size, pixels (matches the font ROM) |
| LABEL_CHARS | 20 (proposed) | 5 | 16 name characters + space + 2 confidence digits + "%" |
| LABEL_W | LABEL_CHARS × 8 = 160 | 8 | Label width, pixels |

### Block Interfaces

**1. Result tables**

| Signal | Dir | Width | Clock | From / to | Meaning |
| --- | --- | --- | --- | --- | --- |
| res_wr, res_idx, res_data | in | 1, 4, 58 | clk_sys | Module pins | Write one entry |
| wr_set | in | 1 | clk_sys | Frame sync | Which of the two tables is written |
| rd_set | in | 1 | clk_pix | Frame sync | Which table is drawn |
| ent[0:15] | out | 16 × 58 | clk_pix | Box comparators, label renderer | All 16 entries of the drawn table, in parallel |

Storage: 2 tables × 16 entries × 58 bits = 1,856 flip-flops.

**2. Frame sync**

| Signal | Dir | Width | Clock | From / to | Meaning |
| --- | --- | --- | --- | --- | --- |
| res_commit | in | 1 | clk_sys | Module pin | New table is complete |
| frame_start | in | 1 | clk_pix | Position counters | Vertical sync edge, where the swap happens |
| res_free | out | 1 | clk_sys | Module pin | LO from res_commit until the swap is seen back on clk_sys |
| wr_set | out | 1 | clk_sys | Result tables | Table being written |
| rd_set | out | 1 | clk_pix | Result tables | Table being drawn |

Crossing: a toggle on res_commit goes clk_sys → clk_pix through a two-flop synchronizer, and the swap toggle comes back clk_pix → clk_sys through another.

**3. Position counters**

| Signal | Dir | Width | Clock | From / to | Meaning |
| --- | --- | --- | --- | --- | --- |
| vid_in_hs, vid_in_vs, vid_in_de | in | 1, 1, 1 | clk_pix | Module pins | Incoming timing |
| px_x | out | 11 | clk_pix | Box comparators, label renderer | Pixel column, 0 – 2047 |
| px_y | out | 10 | clk_pix | Box comparators, label renderer | Pixel row, 0 – 1023 |
| line_start | out | 1 | clk_pix | Box comparators | Rising edge of vid_in_de |
| frame_start | out | 1 | clk_pix | Frame sync, box comparators | Vertical sync edge |

**4. Box comparators**

| Signal | Dir | Width | Clock | From / to | Meaning |
| --- | --- | --- | --- | --- | --- |
| px_x, px_y | in | 11, 10 | clk_pix | Position counters | Current pixel |
| line_start | in | 1 | clk_pix | Position counters | Update the per-line flags |
| ent[i].valid, ent[i].box | in | 16 × (1 + 42) | clk_pix | Result tables | Boxes being drawn |
| edge_hit | out | 16 | clk_pix | Output stage | Pixel is on box i's outline |
| lbl_hit | out | 16 | clk_pix | Label renderer | Pixel is inside box i's label area |
| edge_idx, edge_any | out | 4, 1 | clk_pix | Output stage | Lowest index (highest score) with edge_hit set |
| lbl_idx, lbl_any | out | 4, 1 | clk_pix | Label renderer | Lowest index with lbl_hit set |

Per-line flags, updated one entry at a time during horizontal blanking: row_in, row_edge and row_lbl, 16 bits each (48 flip-flops). Per box, the per-pixel x tests are 5 compares on 11 bits and 3 adders (x_min + OUTLINE_T, x_max − OUTLINE_T, x_min + LABEL_W).

**5. Label renderer**

| Signal | Dir | Width | Clock | From / to | Meaning |
| --- | --- | --- | --- | --- | --- |
| lbl_idx, lbl_any | in | 4, 1 | clk_pix | Box comparators | Which label the pixel is in |
| ent[lbl_idx].class, .confidence, .x_min, .y_min | in | 7, 8, 11, 10 | clk_pix | Result tables | Fields of that entry |
| px_x, px_y | in | 11, 10 | clk_pix | Position counters | Current pixel |
| cfg_wr, cfg_addr, cfg_data | in | 1, 16, 16 | clk_sys | Module pins | Class-name writes, 0x0800 – 0x0FFF (cfg_addr[15:11] = 5'b00001) |
| lbl_px | out | 1 | clk_pix | Output stage | Glyph bit: 1 = text pixel |
| lbl_on | out | 1 | clk_pix | Output stage | Pixel is in a label (background or text) |

Internal widths:

| Signal | Width | Meaning |
| --- | --- | --- |
| dx = px_x − x_min | 8 | Offset into the label, 0 – 159 |
| char_idx = dx[7:3] | 5 | Character position in the label, 0 – 19 |
| glyph_col = dx[2:0] | 3 | Column within the character |
| glyph_row = px_y − (y_min − 16) | 4 | Row within the character |
| Class-name RAM write address / data | 11 / 7 | cfg_addr[10:0] = {class, char}, cfg_data[6:0] (clk_sys) |
| Class-name RAM read address / data | 11 / 7 | {class[6:0], char_idx[3:0]}, ASCII code (clk_pix) |
| conf_pct = confidence × 100 >> 8 | 7 | Confidence in percent, 0 – 99 (× 100 built from shifts and adds) |
| conf_bcd | 8 | Two decimal digits, 4 bits each |
| Font ROM address / data | 11 / 8 | {glyph index[6:0] = ASCII − 0x20, glyph_row[3:0]}, one row of 8 pixels |

**6. Output stage**

| Signal | Dir | Width | Clock | From / to | Meaning |
| --- | --- | --- | --- | --- | --- |
| vid_in_rgb, vid_in_hs, vid_in_vs, vid_in_de | in | 24, 1, 1, 1 | clk_pix | Module pins | Incoming video |
| edge_any, ent[edge_idx].class | in | 1, 7 | clk_pix | Box comparators, result tables | Outline pixel and its class |
| lbl_on, lbl_px, ent[lbl_idx].class | in | 1, 1, 7 | clk_pix | Label renderer, result tables | Label pixel and its class |
| vid_out_rgb, vid_out_hs, vid_out_vs, vid_out_de | out | 24, 1, 1, 1 | clk_pix | Module pins | Video delayed by 4 cycles |

Colour select is a 24-bit 4:1 multiplexer: incoming pixel, box colour, label background (box colour) or label text (proposed white, 24'hFFFFFF). The box colour comes from a 24-bit palette indexed by the class. The delay line is 4 stages × (RGB 24 + hs, vs, de 3) = 108 flip-flops.

## References

[1] K. T. Gribbon, D. G. Bailey, and C. T. Johnston, "Design patterns for image processing algorithm development on FPGAs," in *Proc. IEEE Region 10 Conf. (TENCON)*, Melbourne, Australia, Nov. 2005.
