# Input Capture Requirements

Parent: [I/O Image Processing](img_processing.md)

Receives pixel data from the camera, deserializes the bytes into pixels, converts them to RGB888, and moves them into the system clock domain.

## References
- [Clock Domain Crossing (CDC)](https://anysilicon.com/clock-domain-crossing-cdc/)

## Interfaces
- **Inputs:** camera DVP bus (`pclk`, `vsync`, `href`, 8-bit data), `cfg_done` from Camera Configuration
- **Outputs:** RGB888 pixel stream with start-of-frame and end-of-line flags, frame ID, frame timestamp

## Requirements
- The module shall combine every two camera bytes into one RGB565 pixel.
- The module shall convert RGB565 to RGB888.
- The module shall only start capturing at the beginning of a frame, after `cfg_done` is asserted.
- The module shall discard any frame that is not exactly 640×480.
- The module shall cross from the camera clock to the system clock through an asynchronous FIFO.
- If the FIFO overflows, the module shall drop the rest of that frame and resume at the next frame.
- The module shall tag each frame with an incrementing frame ID and a timestamp.
- The module shall send its output to both the Frame Buffer and the Image Resizer.
- The module shall include a selectable test-pattern generator (colour bars) for bring-up without a camera.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed).

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| Input pixel register | b + 2 (pixel + SOF + EOL) | 18 | 26 |
| x, y counters | ⌈log₂W⌉ + ⌈log₂H⌉ | 19 | 19 |
| Async FIFO control | 8n, n = log₂D + 1 | 88 | 88 |
| Output register | C · b<sub>c</sub> + 2 | 26 | 26 |
| Frame ID + timestamp | w<sub>id</sub> + w<sub>ts</sub> | 40 | 40 |
| **Register bits** | | **191** | **199** |
| FIFO storage (memory) | D · (b + 2), D = 2<sup>⌈log₂(L · W)⌉</sup> = 1,024 | **18,432 bits** | **26,624 bits** |

- **Rates:** average R<sub>in</sub> = 640 × 480 × 30 = 9.22 Mpixel/s = 147.5 Mbit/s (RGB565) or 221.2 Mbit/s (RGB888); peak f<sub>in</sub> = 12 Mpixel/s.
- **FIFO stall absorbed:** D ÷ f<sub>in</sub> = 1,024 ÷ 12 MHz ≈ 85 µs.
- **Why convert after the FIFO:** the FIFO stores the input format b. Converting to the internal C · b<sub>c</sub> = 24 bits first would make every entry 26 bits even for RGB565 input, costing 8,192 extra bits.
- The test-pattern generator reuses the x, y counters.

## Verification
- A camera model that converts an image file into DVP signals. Check that the output matches the Python reference exactly.
- Run the camera and system clocks at unrelated frequencies to exercise the CDC.
- Test a reset mid-frame, a short frame, and FIFO overflow.
