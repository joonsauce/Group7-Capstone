# Video Output Requirements

Parent: [I/O Image Processing](img_processing.md)

Generates display timing, passes each pixel through Object Detection's overlay, then encodes and serializes the result to an HDMI/DVI monitor.

## References
- [TMDS](https://scienceinsights.org/what-is-tmds-the-signal-behind-hdmi-and-dvi/)
- [Clock Domain Crossing (CDC)](https://anysilicon.com/clock-domain-crossing-cdc/)

## Interfaces
- **Inputs:** pixel clock and 5× serial clock, pixel stream from Frame Buffer, modified pixel from Object Detection
- **Outputs:** pixel and (x, y) coordinates to Object Detection, 4 TMDS differential pairs (3 data + clock) to the monitor

## Requirements
- The module shall generate HSYNC, VSYNC, and data-enable timing for the display mode set by the Object Detection clock requirements.
- The module shall send each pixel and its (x, y) position to Object Detection and receive the modified pixel back after a fixed delay.
- The module shall have a bypass mode that skips the overlay.
- The module shall TMDS-encode each colour channel (8 bits → 10 bits).
- The module shall serialize each 10-bit symbol using the FPGA's output serializer primitives.
- If the Frame Buffer runs out of pixels, the module shall output a solid colour and keep the sync timing correct.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed). This block adds d, the overlay latency in cycles (example 8).

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| h, v timing counters | ⌈log₂H<sub>tot</sub>⌉ + ⌈log₂V<sub>tot</sub>⌉ | 20 | 20 |
| Pixel input register | b | 16 | 24 |
| Overlay interface | C · b<sub>c</sub> + ⌈log₂W⌉ + ⌈log₂H⌉ | 43 | 43 |
| Sync / data-enable delay | 3 · d | 24 | 24 |
| Channel encoders | C × (9 intermediate + 5 running disparity + s output) | 72 | 72 |
| Serializer shift registers | (C + 1) · s | 40 | 40 |
| **Register bits** | | **215** | **223** |
| Memory | | 0 | 0 |

- **Clocks and rates:** f<sub>pix</sub> = H<sub>tot</sub> · V<sub>tot</sub> · F<sub>out</sub> = 800 × 525 × 60 = 25.2 MHz. Each lane carries s · f<sub>pix</sub> = 252 Mbit/s; 4 lanes = 1.01 Gbit/s. The shift registers run at s · f<sub>pix</sub> = 252 MHz (126 MHz using both clock edges).
- **Other resolutions:** 1280 × 720 at 60 Hz (1650 × 750 total) gives f<sub>pix</sub> = 74.25 MHz and 742.5 Mbit/s per lane; counters grow to 11 + 10 bits.
- **Memory = 0:** read-ahead buffering is owned by the Frame Buffer.

## Verification
- Check that the TMDS encoder matches a Python reference for all 256 input values.
- Check that the sync timing matches the display mode's timing table.
- On hardware: show colour bars on a monitor before connecting the camera.

## Open Questions
- Does the chosen board connect HDMI directly to FPGA pins, or through an HDMI transmitter chip? A transmitter chip would replace the TMDS encoder and serializer.
