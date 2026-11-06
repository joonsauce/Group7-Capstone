# Input Capture Requirements

Parent: [I/O Image Processing](img_processing.md)

Receives pixel data from the camera, deserializes the bytes into pixels, and moves them into the system clock domain through the Control Unit's asynchronous FIFO.

## References
- [Clock Domain Crossing (CDC)](https://anysilicon.com/clock-domain-crossing-cdc/)
- Control Unit Input Synchronizer requirements (#10, `CUD_input_synchronizer_requirements.md`)

## Interfaces
- **Inputs:** camera DVP bus (`pclk`, `vsync`, `href`, `d[7:0]`), `clk_sys`, `rst`, `cam_cfg_done` from Camera Configuration
- **Outputs:** RGB565 pixel stream to the Frame Buffer and RGB888 pixel stream to the Image Resizer, both with start-of-frame, end-of-line and frame-drop flags; frame ID, frame timestamp

## Requirements
- The module shall combine every two camera bytes into one RGB565 pixel, so `pclk` runs at twice the pixel rate.
- The module shall only start capturing at the beginning of a frame, after `cam_cfg_done` is asserted.
- The module shall discard any frame that is not exactly 640×480.
- The module shall cross from `pclk` to `clk_sys` through the asynchronous FIFO from the Control Unit's Input Synchronizer. The Control Unit builds and verifies that circuit; this module instantiates it and owns how it is used.
- The module shall never back-pressure the camera, since the camera cannot stall. The FIFO's full flag shall not be connected to the camera.
- If the FIFO is full when a pixel arrives, the module shall stop writing that frame, mark it as dropped so the Frame Buffer and Image Resizer discard what they already received of it, increment a dropped-frame counter, and resume at the next start of frame.
- The module shall send RGB565 pixels to the Frame Buffer, and convert them to RGB888 for the Image Resizer.
- The module shall tag each frame with an incrementing frame ID and a timestamp.
- The module shall include a selectable test-pattern generator (colour bars) for bring-up without a camera.

## Reset Behavior
- When `rst` is asserted, the FIFO shall be empty, both output streams shall be invalid, and the frame ID and dropped-frame counters shall be 0.
- After `rst` is released, the module shall wait for the next start of frame before capturing.
- A reset during a frame shall drop that frame.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed).

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| Input pixel register | b + 2 (pixel + SOF + EOL) | 18 | 26 |
| x, y counters | ⌈log₂W⌉ + ⌈log₂H⌉ | 19 | 19 |
| Async FIFO control (Control Unit synchronizer) | 8n, n = log₂D + 1 | 88 | 88 |
| Frame Buffer output register | b + 2 | 18 | 26 |
| Resizer output register | C · b<sub>c</sub> + 2 | 26 | 26 |
| Frame ID + timestamp | w<sub>id</sub> + w<sub>ts</sub> | 40 | 40 |
| Dropped-frame counter | w<sub>id</sub> | 8 | 8 |
| **Register bits** | | **217** | **233** |
| FIFO storage (memory) | D · (b + 2), D = 2<sup>⌈log₂(L · W)⌉</sup> = 1,024 | **18,432 bits** | **26,624 bits** |

- **Rates:** average R<sub>in</sub> = 640 × 480 × 30 = 9.22 Mpixel/s = 147.5 Mbit/s (RGB565) or 221.2 Mbit/s (RGB888); peak f<sub>in</sub> = 12 Mpixel/s, so `pclk` = 2 · f<sub>in</sub> = 24 MHz.
- **FIFO stall absorbed:** D ÷ f<sub>in</sub> = 1,024 ÷ 12 MHz ≈ 85 µs.
- **Why convert after the FIFO:** the FIFO stores the input format b. Converting to the internal C · b<sub>c</sub> = 24 bits first would make every entry 26 bits even for RGB565 input, costing 8,192 extra bits.
- The test-pattern generator reuses the x, y counters.

## Verification
- A camera model that converts an image file into DVP signals. Check that the output matches the Python reference exactly.
- Run `pclk` and `clk_sys` at unrelated frequencies to exercise the CDC.
- Test a reset mid-frame, a short frame, and FIFO overflow. On overflow, check that the frame is marked as dropped, the counter increments, and capture resumes at the next frame.
