# Frame Buffer Requirements

Parent: [I/O Image Processing](img_processing.md)

Stores a reduced copy of each captured frame (320×240 RGB332) in on-chip block RAM (BRAM) so the display can read it at its own refresh rate while the camera writes at 30 fps. Frames are downscaled 2× on write and upscaled 2× on read, so the display still sees 640×480. Frames never go through Memory Management or external DRAM.

## References
- [Clock Domain Crossing (CDC)](https://anysilicon.com/clock-domain-crossing-cdc/)

## Sizing
- One 320×240 RGB332 (8 bits) frame = 76,800 pixels = 614,400 bits (76.8 KB)
- Three frames = 1.84 Mbit (230 KB), one eighth of three 640×480 RGB565 frames (14.7 Mbit). Other options are in the [Resource Budget](#resource-budget)

## Interfaces
- **Inputs:** `clk_sys`, `clk_pix`, `rst`, 640×480 RGB565 pixel stream from Input Capture (with start-of-frame, end-of-line and frame-drop flags), frame ID, pixel read requests from Video Output (one per active 640×480 display pixel, in raster order)
- **Outputs:** RGB888 pixel stream to Video Output (`clk_pix` domain), which passes it to Object Detection as a complete frame; frame ID of the frame being displayed
- Display coordinates stay 640×480, so Object Detection's box mapping does not depend on the stored resolution.

## Requirements
- The module shall store frames in on-chip BRAM, with the write port on `clk_sys` and the read port on `clk_pix`.
- Pixel data shall cross from `clk_sys` to `clk_pix` only through the dual-clock BRAM. Only the buffer indices shall cross through synchronizers.
- The module shall use at least three buffers, so the camera and display never access the same buffer at once.
- The module shall accept one input pixel per `clk_sys` cycle and shall never back-pressure Input Capture.
- The module shall downscale each 640×480 frame 2× to 320×240 by averaging each 2×2 block of input pixels, per channel, in RGB565.
- The module shall store each averaged pixel in RGB332 by keeping the most significant bits of each channel's 4-pixel sum: R = sum<sub>R</sub>[6:4], G = sum<sub>G</sub>[7:5], B = sum<sub>B</sub>[6:5].
- The module shall upscale 2× on read by pixel and line replication: for display pixel (x, y), it shall return stored pixel (⌊x/2⌋, ⌊y/2⌋) of the frame being displayed.
- The module shall convert each stored pixel to RGB888 on read by bit replication: R<sub>8</sub> = {R, R, R[2:1]}, G<sub>8</sub> = {G, G, G[2:1]}, B<sub>8</sub> = {B, B, B, B}.
- A frame shall become available for display only once its last stored pixel (319, 239) has been written. A frame marked as dropped by Input Capture shall never be displayed.
- At the start of each display frame, the module shall display the newest complete frame.
- If no new frame is ready, the module shall display the previous frame again.
- The module shall return each requested pixel to Video Output after a fixed read latency r (2 `clk_pix` cycles baseline).
- The module shall keep each frame's ID with the stored frame.

## Reset Behavior
- When `rst` is asserted, no buffer shall be marked complete, and the write and read address counters, the downscale and upscale phase bits, and stored frame IDs shall be 0.
- BRAM contents, including the downscale line buffer, do not need to be cleared.
- After `rst` is released, the write side shall start at the next start of frame.
- Until the first complete frame is stored after reset, Video Output shall show a solid colour (see [Video Output](video_output.md)).
- The read side shall reset on `rst` only, never on pipeline stage resets or stalls, so the display is not blanked by an accelerator reset.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed). This block uses the stored resolution W<sub>s</sub> × H<sub>s</sub> = W/2 × H/2 and the stored pixel width b<sub>s</sub>; b is the captured pixel width from Input Capture.

**Frame storage (BRAM):**

| Option | Formula N<sub>buf</sub> · W<sub>s</sub> · H<sub>s</sub> · b<sub>s</sub> | Storage |
|--------|---------|---------|
| 3 × 320×240 RGB332 (baseline) | 3 · 76,800 · 8 | 1.84 Mbit (230 KB) |
| 2 × 320×240 RGB332 | 2 · 76,800 · 8 | 1.23 Mbit (154 KB) |
| 4 × 320×240 RGB332 (one extra frame for OD-3(b)) | 4 · 76,800 · 8 | 2.46 Mbit (307 KB) |
| 3 × 320×240 RGB565 | 3 · 76,800 · 16 | 3.7 Mbit (461 KB) |
| 3 × 640×480 RGB565 (no downscale, for comparison) | 3 · 307,200 · 16 | 14.7 Mbit (1.84 MB) |

- **Port rates:** the write port takes one stored pixel per 2×2 input block, only on odd input lines and at most every second `clk_sys` cycle (average R<sub>in</sub> ÷ 4 = 2.30 Mpixel/s); the read port gives one pixel per active `clk_pix` cycle (25.175 MHz), reading each stored pixel again for its repeats. Each port is used only by this module, so there is no shared-bandwidth budget.
- **Addressing:** the buffers are packed back to back (N<sub>buf</sub> · W<sub>s</sub> · H<sub>s</sub> = 230,400 words, 18-bit address). Each buffer's base address (0, 76,800, 153,600) is a constant, so no multiplier is needed.

**Logic around the storage** (columns are the captured format b):

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| Write + read address counters | 2 × ⌈log₂(N<sub>buf</sub> · W<sub>s</sub> · H<sub>s</sub>)⌉ (pixel address) | 36 | 36 |
| Read line-start address (line replication) | ⌈log₂(N<sub>buf</sub> · W<sub>s</sub> · H<sub>s</sub>)⌉ | 18 | 18 |
| Phase bits (x, y on write and read sides) | 4 | 4 | 4 |
| Downscale line buffer address | ⌈log₂W<sub>s</sub>⌉ | 9 | 9 |
| Held first pixel of each horizontal pair | b | 16 | 24 |
| Stored pixel register (RGB332) | b<sub>s</sub> | 8 | 8 |
| Buffer indices (write, display, newest) | 3 × ⌈log₂N<sub>buf</sub>⌉ | 6 | 6 |
| Index crossings (newest → `clk_pix`, display → `clk_sys`) | 2 × 2 stages × (⌈log₂N<sub>buf</sub>⌉ + 1 toggle bit) | 12 | 12 |
| Stored frame IDs | N<sub>buf</sub> · w<sub>id</sub> | 24 | 24 |
| Output register (RGB888) | C · b<sub>c</sub> | 24 | 24 |
| **Register bits** | | **157** | **165** |
| Frame storage (memory) | N<sub>buf</sub> · W<sub>s</sub> · H<sub>s</sub> · b<sub>s</sub> | **1.84 Mbit** | **1.84 Mbit** |
| Downscale line buffer (memory) | W<sub>s</sub> · (b + C) (horizontal pair sums, 1 extra bit per channel) | **6,080 bits** | **8,640 bits** |

- **Downscale:** on even input lines, the sum of each horizontal pixel pair is written to the line buffer. On odd lines, the current pair is added to the stored sum and the result is truncated to RGB332 and written to BRAM.
- **Upscale:** the read address advances every second display pixel. At the end of an even display line it returns to the line-start address; at the end of an odd line the line-start address moves to the next stored line.
- **Each extra stored frame** (OD-3) adds W<sub>s</sub> · H<sub>s</sub> · b<sub>s</sub> = 614,400 bits of storage and w<sub>id</sub> + a few index bits.
- **No FIFOs:** the dual-clock BRAM replaces the write and read FIFOs a DRAM-backed buffer would need, since BRAM has a fixed read latency and never stalls.

## Verification
- Check that the stored frames and the RGB888 output match a Python reference model exactly (2×2 average, RGB332 truncation, replication upscale, bit-replication to RGB888), using gradient, checkerboard and real camera images.
- Check that each stored pixel is repeated over exactly a 2×2 block of display pixels, including at the right and bottom edges.
- Test the camera at 30 fps against the display at 59.94 Hz, and with the camera stopped.
- Check that the display never reads the buffer being written.
- Check that a frame marked as dropped, including on an odd input line, is never displayed, and that the previous frame repeats instead.
- Run `clk_sys` and `clk_pix` at unrelated frequencies to exercise the index crossings.

## Open Questions
- Is RGB332 colour banding acceptable on the demo display? If not, 3 × 320×240 RGB565 (3.7 Mbit) is the next option.
- How many frames should be stored? Three is the minimum; box/frame alignment (OD-3) may need more.
