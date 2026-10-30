# Image Resizer Requirements

Parent: [I/O Image Processing](img_processing.md)

Crops or letterboxes, then scales, each captured frame to the accelerator's input resolution.

## References
- AlAli et al., "Implementing image processing algorithms in FPGA hardware" [3] in the proposal
- Configuration map in Object Detection's [Model Compiler Requirements](../obj_detection/model_compiler.md)

## Interfaces
- **Inputs:** `clk_sys`, `rst`, RGB888 pixel stream from Input Capture, `in_buf_free` from Digital Logic Control, configuration interface (`cfg_wr`, `cfg_addr[11:0]`, `cfg_data[15:0]`, `cfg_done`) from the configuration loader
- **Outputs:** input tensor stream (unsigned 8-bit RGB, valid/ready) to the accelerator input buffer, `tensor_done` to Digital Logic Control, frame ID

## Signals
- `in_buf_free`: HI when the accelerator input buffer can accept one complete tensor. Driven by Digital Logic Control.
- `tensor_done`: HI for one `clk_sys` cycle after the last value of a tensor has been accepted. Tells Digital Logic Control a complete tensor is ready.

## Requirements
- The module shall crop or letterbox the 640×480 frame to the accelerator's aspect ratio, then scale it to the input resolution (TBD, see OD-4).
- The maximum output resolution shall be a synthesis parameter.
- The crop/letterbox mode, offsets and scale factors shall be loaded at startup from the configuration image, the same one that sets Object Detection's box mapping, so the two always agree. The configuration addresses shall be added to the model compiler's configuration map.
- The module shall not output a tensor until `cfg_done` is asserted.
- The module shall never back-pressure Input Capture.
- The module shall sample `in_buf_free` on the first pixel of each frame. Changes during a frame shall be ignored.
- If `in_buf_free` is HI on the first pixel, the module shall send the whole tensor for that frame and assert `tensor_done` after its last value.
- If `in_buf_free` is LO on the first pixel, the module shall skip that whole frame and increment a skipped-frame counter.
- Once a tensor has started, the input buffer shall accept it at least as fast as the module produces it. The module shall not stall mid-tensor.
- If Input Capture marks a frame as dropped while its tensor is being sent, the module shall stop that tensor and shall not assert `tensor_done`.
- The scaling algorithm (nearest-neighbour, bilinear, or area) shall be chosen by the Phase 1 algorithm study.
- The module shall output unsigned 8-bit RGB. Quantization is handled by Digital Logic Optimization.
- The module shall process at least one input pixel per clock cycle.

## Reset Behavior
- When `rst` is asserted, the output stream shall be invalid, `tensor_done` shall be LO, and any partial tensor shall be discarded.
- The crop and scale settings shall be cleared, and shall be reloaded from the configuration image before `cfg_done` is asserted again.
- After `rst` is released, the next tensor shall start at the next start of frame.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed). The resizer works on the internal C × b<sub>c</sub> = 24-bit format, so its usage does not depend on the captured format b or the stored format b<sub>s</sub>. Sized for **bilinear** scaling (the most expensive likely algorithm), separable, vertical first:
1. `v = p_prev + β·(p_cur − p_prev)` → 1 multiply per channel.
2. `out = v_prev + α·(v_cur − v_prev)` → 1 multiply per channel.

| Item | Formula | Example (W<sub>c</sub> = 640, b<sub>c</sub> = 8, C = 3) |
|------|---------|---------|
| Line buffer (memory) | W<sub>c</sub> · C · b<sub>c</sub> | **15,360 bits** |
| Multipliers | 2 · C, each (b<sub>c</sub> + 1) × b<sub>c</sub> → 2b<sub>c</sub> + 1 bit product | **6 × (9 × 8 → 17 bit)** |
| Multiply rate | 2 · C · R<sub>in</sub> average, 2 · C · f<sub>in</sub> peak | ≤ 55.3 M/s, ≤ 72 M/s |
| Line buffer address | ⌈log₂W<sub>c</sub>⌉ | 10 |
| Crop x, y counters | ⌈log₂W⌉ + ⌈log₂H⌉ | 19 |
| Source-coordinate accumulators | (⌈log₂W⌉ + 8) + (⌈log₂H⌉ + 8), 8 fractional bits | 35 |
| Blend pipeline | 2 stages × C × (2b<sub>c</sub> inputs + (b<sub>c</sub> + 1) difference + (2b<sub>c</sub> + 1) product) | 252 |
| Crop / scale parameters (from configuration) | 4 × 16 | 64 |
| Output register | C · b<sub>c</sub> + 2 | 26 |
| Frame ID | w<sub>id</sub> | 8 |
| Skipped-frame counter | w<sub>id</sub> | 8 |
| **Register bits** | | **422** |
| Output tensor | W<sub>t</sub> · H<sub>t</sub> · C · b<sub>c</sub> | 1,204,224 bits (150,528 B) at 224 × 224; 36.1 Mbit/s at 30 fps |

**Other algorithms:**
- **Nearest-neighbour:** 0 multipliers, 0 memory; only the counters, accumulators, output register and parameters (~160 register bits).
- **Area (box) filter:** replaces the line buffer with one accumulator per output column: W<sub>t</sub> · C · (b<sub>c</sub> + ⌈log₂(⌈W/W<sub>t</sub>⌉ · ⌈H/H<sub>t</sub>⌉)⌉) = 224 × 3 × 12 = 8,064 bits, plus a divide or reciprocal multiply per channel.
- **Square crop** (W<sub>c</sub> = 480): line buffer 11,520 bits.

## Verification
- Check that the output matches a Python reference model exactly, using gradient, checkerboard, and real camera images, for both crop and letterbox settings.
- Toggle `in_buf_free` randomly, including mid-frame, and check that every output tensor is complete and `tensor_done` fires once per tensor.
- Mark a frame as dropped mid-tensor and check that `tensor_done` is not asserted for it.
