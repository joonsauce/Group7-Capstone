# Frame Buffer Requirements

Parent: [I/O Image Processing](img_processing.md)

Stores captured frames in on-chip block RAM (BRAM) so the display can read them at its own refresh rate while the camera writes at 30 fps. Frames never go through Memory Management or external DRAM.

## References
- [Clock Domain Crossing (CDC)](https://anysilicon.com/clock-domain-crossing-cdc/)

## Sizing
- One 640×480 RGB565 (16 bits) frame = 614 KB (4.9 Mbit)
- Three frames = 14.7 Mbit (1.84 MB). How many frames, at what resolution and format, fit in the chosen board's BRAM is decided by OD-2; options are in the [Resource Budget](#resource-budget)

## Interfaces
- **Inputs:** `clk_sys`, `clk_pix`, `rst`, RGB565 pixel stream from Input Capture (with start-of-frame, end-of-line and frame-drop flags), frame ID, pixel read requests from Video Output
- **Outputs:** RGB888 pixel stream to Video Output (`clk_pix` domain), which passes it to Object Detection as a complete frame; frame ID of the frame being displayed

## Requirements
- The module shall store frames in on-chip BRAM, with the write port on `clk_sys` and the read port on `clk_pix`.
- Pixel data shall cross from `clk_sys` to `clk_pix` only through the dual-clock BRAM. Only the buffer indices shall cross through synchronizers.
- The module shall use at least three buffers, so the camera and display never access the same buffer at once.
- The module shall store pixels in the stored format b (RGB565 baseline) and convert them to RGB888 on read.
- A frame shall become available for display only once its last pixel has been written. A frame marked as dropped by Input Capture shall never be displayed.
- At the start of each display frame, the module shall display the newest complete frame.
- If no new frame is ready, the module shall display the previous frame again.
- The module shall return each requested pixel to Video Output after a fixed read latency r (2 `clk_pix` cycles baseline).
- The module shall keep each frame's ID with the stored frame.

## Reset Behavior
- When `rst` is asserted, no buffer shall be marked complete, and the write and read address counters and stored frame IDs shall be 0.
- BRAM contents do not need to be cleared.
- Until the first complete frame is stored after reset, Video Output shall show a solid colour (see [Video Output](video_output.md)).
- The read side shall reset on `rst` only, never on pipeline stage resets or stalls, so the display is not blanked by an accelerator reset.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed).

**Frame storage (BRAM):**

| Option | Formula N<sub>buf</sub> · W · H · b | Storage |
|--------|---------|---------|
| 3 × 640×480 RGB565 (baseline) | 3 · 307,200 · 16 | 14.7 Mbit (1.84 MB) |
| 3 × 640×480 RGB888 | 3 · 307,200 · 24 | 22.1 Mbit (2.76 MB) |
| 3 × 640×480 RGB444 | 3 · 307,200 · 12 | 11.1 Mbit (1.38 MB) |
| 2 × 640×480 RGB565 | 2 · 307,200 · 16 | 9.8 Mbit (1.23 MB) |
| 3 × 320×240 RGB565 (display upscales 2×) | 3 · 76,800 · 16 | 3.7 Mbit (461 KB) |

- **Port rates:** the write port takes at most one pixel per `clk_sys` cycle (average R<sub>in</sub> = 9.22 Mpixel/s); the read port gives one pixel per `clk_pix` cycle (25.175 MHz). Each port is used only by this module, so there is no shared-bandwidth budget.

**Logic around the storage:**

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| Write + read address counters | 2 × ⌈log₂(N<sub>buf</sub> · W · H)⌉ (pixel address) | 40 | 40 |
| Buffer indices (write, display, newest) | 3 × ⌈log₂N<sub>buf</sub>⌉ | 6 | 6 |
| Index crossings (newest → `clk_pix`, display → `clk_sys`) | 2 × 2 stages × (⌈log₂N<sub>buf</sub>⌉ + 1 toggle bit) | 12 | 12 |
| Stored frame IDs | N<sub>buf</sub> · w<sub>id</sub> | 24 | 24 |
| Output register (RGB888) | C · b<sub>c</sub> | 24 | 24 |
| **Register bits** | | **106** | **106** |
| Frame storage (memory) | N<sub>buf</sub> · W · H · b | **14.7 Mbit** | **22.1 Mbit** |

- **Each extra stored frame** (OD-3) adds W · H · b bits of storage and w<sub>id</sub> + a few index bits.
- **No FIFOs:** the dual-clock BRAM replaces the write and read FIFOs a DRAM-backed buffer would need, since BRAM has a fixed read latency and never stalls.

## Verification
- Test the camera at 30 fps against the display at 59.94 Hz, and with the camera stopped.
- Check that the display never reads the buffer being written.
- Check that a frame marked as dropped is never displayed, and that the previous frame repeats instead.
- Run `clk_sys` and `clk_pix` at unrelated frequencies to exercise the index crossings.

## Open Questions
- How many frames should be stored, at what resolution and format? This depends on the board's BRAM (OD-2) and on box/frame alignment (OD-3).
