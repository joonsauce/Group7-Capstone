# Overlay Renderer Requirements

## Input Pins
- clk_sys: Comes from clock source.
- clk_pix: pixel clock of the video output. Comes from clock source.
- rst: active-high reset. Comes from top level.
- res_wr: result write enable. Comes from NMS unit.
- res_idx: result entry index (16 entries). Comes from NMS unit.
- res_data: result entry {valid, class, confidence, box}. Comes from NMS unit.
- res_commit: all results for this tensor have been written. Comes from NMS unit.
- cfg_wr: configuration write enable, HI for one clk_inf cycle per value. Comes from configuration loader.
- cfg_addr: configuration address (see the configuration map in [Model Compiler Requirements](model_compiler.md)). Comes from configuration loader.
- cfg_data: configuration value. Comes from configuration loader.
- cfg_done: HI once every setting has been loaded. Comes from configuration loader.
- vid_in_rgb: input pixel. Comes from video input.
- vid_in_hs: input horizontal sync. Comes from video input.
- vid_in_vs: input vertical sync. Comes from video input.
- vid_in_de: input data enable, HI during visible pixels. Comes from video input.

## Output Pins
- res_free: ready for new results. Connects to NMS unit.
- vid_out_rgb: output pixel. Connects to video output.
- vid_out_hs: output horizontal sync. Connects to video output.
- vid_out_vs: output vertical sync. Connects to video output.
- vid_out_de: output data enable. Connects to video output.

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

## References

[1] K. T. Gribbon, D. G. Bailey, and C. T. Johnston, "Design patterns for image processing algorithm development on FPGAs," in *Proc. IEEE Region 10 Conf. (TENCON)*, Melbourne, Australia, Nov. 2005.
