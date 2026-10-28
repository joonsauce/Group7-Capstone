# Video Output Requirements

Parent: [I/O Image Processing](img_processing.md)

Generates display timing, reads each frame from the Frame Buffer, sends it through Object Detection's overlay as a video stream, then encodes and serializes the result to an HDMI/DVI monitor.

## References
- [TMDS](https://scienceinsights.org/what-is-tmds-the-signal-behind-hdmi-and-dvi/)
- [Clock Domain Crossing (CDC)](https://anysilicon.com/clock-domain-crossing-cdc/)
- Object Detection's [Overlay Renderer Requirements](../obj_detection/ovl_render.md)

## Interfaces
- **Inputs:** `clk_pix` and `clk_disp` (5× `clk_pix`) from the Control Unit's clock divider, `rst`, `ovl_bypass`, RGB888 pixel stream from the Frame Buffer, annotated video stream back from Object Detection (the overlay's `vid_out_rgb[23:0]`, `vid_out_hs`, `vid_out_vs`, `vid_out_de`)
- **Outputs:** pixel read requests to the Frame Buffer, the frame to Object Detection as a video stream (into the overlay's `vid_in_rgb[23:0]`, `vid_in_hs`, `vid_in_vs`, `vid_in_de`), 4 TMDS differential pairs (3 data + clock) to the monitor

```
timing generator + Frame Buffer read → vid_in_* → overlay (Object Detection) → vid_out_* → TMDS encode → serialize → monitor
```

## Requirements
- The module shall own the display mode (OD-5). The baseline is 640×480 at 59.94 Hz with `clk_pix` = 25.175 MHz.
- The module shall generate HSYNC, VSYNC and data-enable timing for that mode.
- The module shall delay its sync and data-enable signals by the Frame Buffer read latency r, so each pixel lines up with its timing.
- The module shall send each complete frame to Object Detection as a video stream (RGB888 + HSYNC + VSYNC + DE), not as pixels and coordinates.
- The module shall TMDS-encode the stream returned by the overlay, using the overlay's own delayed sync signals. The overlay's fixed delay (d = 4 `clk_pix` cycles) therefore needs no compensation here.
- When `ovl_bypass` is HI, the module shall send its own stream straight to the TMDS encoder and skip the overlay. Changes to `ovl_bypass` shall take effect only during vertical blanking.
- The module shall TMDS-encode each colour channel (8 bits → 10 bits).
- The module shall serialize each 10-bit symbol using the FPGA's output serializer primitives.
- Until the Frame Buffer holds a complete frame, the module shall output a solid colour and keep the sync timing correct.

## Reset Behavior
- When `rst` is asserted, the timing counters shall be 0, HSYNC, VSYNC and DE shall be inactive, and the encoders shall output blanking (control) symbols.
- After `rst` is released, the module shall start a new display frame from the top-left corner.
- The module shall reset on `rst` only, never on pipeline stage resets or stalls, so the display keeps running while the accelerator is reset.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed). This block adds r, the Frame Buffer read latency in cycles (example 2).

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| h, v timing counters | ⌈log₂H<sub>tot</sub>⌉ + ⌈log₂V<sub>tot</sub>⌉ | 20 | 20 |
| Pixel input register (RGB888 from Frame Buffer) | C · b<sub>c</sub> | 24 | 24 |
| Video stream to overlay | C · b<sub>c</sub> + 3 (HSYNC, VSYNC, DE) | 27 | 27 |
| Video stream from overlay | C · b<sub>c</sub> + 3 | 27 | 27 |
| Sync / data-enable alignment | 3 · r | 6 | 6 |
| Channel encoders | C × (9 intermediate + 5 running disparity + s output) | 72 | 72 |
| Serializer shift registers | (C + 1) · s | 40 | 40 |
| **Register bits** | | **216** | **216** |
| Memory | | 0 | 0 |

- **Clocks and rates:** f<sub>pix</sub> = H<sub>tot</sub> · V<sub>tot</sub> · F<sub>out</sub> = 800 × 525 × 59.94 Hz = 25.175 MHz (VESA 640×480@60). Each lane carries s · f<sub>pix</sub> = 251.75 Mbit/s; 4 lanes = 1.007 Gbit/s. The shift registers run at s · f<sub>pix</sub> = 251.75 MHz (125.875 MHz using both clock edges).
- **Overlay delay:** d = 4 cycles is absorbed by the overlay, which returns its own delayed sync signals, so it adds no registers here.
- **Other resolutions:** 1280 × 720 at 60 Hz (1650 × 750 total) gives f<sub>pix</sub> = 74.25 MHz and 742.5 Mbit/s per lane; counters grow to 11 + 10 bits. This is the overlay's maximum pixel clock.
- **Memory = 0:** all pixel storage is in the Frame Buffer's BRAM.

## Verification
- Check that the TMDS encoder matches a Python reference for all 256 input values.
- Check that the sync timing matches the display mode's timing table.
- With an overlay model that delays by 4 cycles, check that the output timing still matches the table, and that toggling `ovl_bypass` causes no sync glitch outside vertical blanking.
- On hardware: show colour bars on a monitor before connecting the camera.

## Open Questions
- Does the chosen board connect HDMI directly to FPGA pins, or through an HDMI transmitter chip? A transmitter chip would replace the TMDS encoder and serializer.
