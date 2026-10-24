# Image Resizer Requirements

Parent: [I/O Image Processing](img_processing.md)

Crops and scales each captured frame to the accelerator's input resolution.

## References
- AlAli et al., "Implementing image processing algorithms in FPGA hardware" [3] in the proposal

## Interfaces
- **Inputs:** RGB888 pixel stream from Input Capture, `acc_ready` from Digital Logic Control
- **Outputs:** resized pixel stream (8-bit RGB) to the accelerator, frame ID, crop offset and scale factors for Object Detection

## Requirements
- The module shall crop the 640×480 frame to the accelerator's aspect ratio, then scale it to the input resolution (TBD, see OD-4).
- The output resolution shall be a parameter.
- The scaling algorithm (nearest-neighbour, bilinear, or area) shall be chosen by the Phase 1 algorithm study.
- If `acc_ready` is low at the start of a frame, the module shall skip that whole frame.
- The module shall output unsigned 8-bit RGB. Quantization is handled by Digital Logic Optimization.
- The module shall output the crop offset and scale factors, so Object Detection can map boxes back to display coordinates.
- The module shall process at least one input pixel per clock cycle.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed). The resizer works on the internal C × b<sub>c</sub> = 24-bit format, so its usage does not depend on the stored format b. Sized for **bilinear** scaling (the most expensive likely algorithm), separable, vertical first:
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
| Crop / scale parameters | 4 × 16 | 64 |
| Output register | C · b<sub>c</sub> + 2 | 26 |
| Frame ID | w<sub>id</sub> | 8 |
| **Register bits** | | **414** |
| Output tensor | W<sub>t</sub> · H<sub>t</sub> · C · b<sub>c</sub> | 1,204,224 bits (150,528 B) at 224 × 224; 36.1 Mbit/s at 30 fps |

**Other algorithms:**
- **Nearest-neighbour:** 0 multipliers, 0 memory; only the counters, accumulators, output register and parameters (~150 register bits).
- **Area (box) filter:** replaces the line buffer with one accumulator per output column: W<sub>t</sub> · C · (b<sub>c</sub> + ⌈log₂(⌈W/W<sub>t</sub>⌉ · ⌈H/H<sub>t</sub>⌉)⌉) = 224 × 3 × 12 = 8,064 bits, plus a divide or reciprocal multiply per channel.
- **Square crop** (W<sub>c</sub> = 480): line buffer 11,520 bits.

## Verification
- Check that the output matches a Python reference model exactly, using gradient, checkerboard, and real camera images.
- Toggle `acc_ready` randomly and check that every output frame is complete.
