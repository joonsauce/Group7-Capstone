# I/O Image Processing Module Requirements

This module moves image data between the outside world and the accelerator. It configures and captures frames from the camera, buffers a reduced 320×240 copy of each in on-chip BRAM for the display, resizes a copy to the accelerator core's input resolution, and serializes the annotated video stream out to a display.

## Key Terms
- **SerDes**: Serializer/Deserializer
- **DVP**: Digital Video Port. A parallel camera interface made up of an 8–10 bit data bus, PCLK, HREF, and VSYNC
- **SCCB**: Serial Camera Control Bus. OmniVision's I²C-compatible register-configuration bus (https://people.ece.cornell.edu/land/courses/ece4760/FinalProjects/f2021/jfw225_aei23_dsb298/jfw225_aei23_dsb298/SCCBSpec_AN.pdf)
- **TMDS**: Transition-Minimized Differential Signalling. The physical layer used by DVI/HDMI (https://scienceinsights.org/what-is-tmds-the-signal-behind-hdmi-and-dvi/)
- **CDC**: Clock Domain Crossing (https://anysilicon.com/clock-domain-crossing-cdc/)
- **BRAM**: on-chip block RAM
- **RGB332**: 8-bit pixel format with 3 bits red, 3 bits green and 2 bits blue
- **Input tensor**: the resized frame in the layout the accelerator core consumes
- **Frame**: one complete image. A *partial frame* is never a valid unit of transfer
- **Video stream**: a frame sent one pixel per `clk_pix` cycle with HSYNC, VSYNC and data-enable (DE), as on a display cable
- **Asserted / HI**: the signal is at logic 1 (a level). Edges are always called out as "rises" or "falls"

## Scope
**In scope:** camera register configuration, pixel capture and deserialization, colour-format conversion, frame buffering in BRAM, resizing/cropping to the accelerator input, display timing generation, TMDS encoding and output serialization, and integrating the Control Unit's input synchronizer into the camera path.

**Out of scope:** quantization of the input tensor (Digital Logic Optimization), drawing bounding boxes and labels (Object Detection/Classification), clock generation and division (Control Unit), and the design of the async FIFO synchronizer circuit (Control Unit). This module exposes the interfaces those modules plug into. Frames never go through Memory Management or external DRAM.

## Sub-modules

| ID | Sub-module | Summary | Requirements |
|----|------------|---------|--------------|
| IMG-CFG | Camera Configuration | SCCB master and register ROM that bring the sensor up at reset | [cam_config.md](cam_config.md) |
| IMG-CAP | Input Capture | Camera interface, deserialization, format conversion, CDC into `clk_sys` through the Control Unit's async FIFO | [input_capture.md](input_capture.md) |
| IMG-FB  | Frame Buffer | Multi-buffered 320×240 RGB332 frame storage in BRAM (2× downscale on write, 2× upscale on read) that decouples camera rate from display rate | [frame_buffer.md](frame_buffer.md) |
| IMG-RSZ | Image Resizer | Crop or letterbox, then scale to the accelerator input resolution, and emit the input tensor | [resizer.md](resizer.md) |
| IMG-OUT | Video Output | Display timing, video stream to and from the overlay, TMDS encoding and output serializer | [video_output.md](video_output.md) |

```mermaid
flowchart LR
    CAM[Camera sensor] -- DVP --> CAP[IMG-CAP<br/>Input Capture<br/>+ Control Unit async FIFO]
    CFG[IMG-CFG<br/>Camera Config] -- SCCB --> CAM
    CAP -- RGB565 --> FB[IMG-FB<br/>Frame Buffer<br/>BRAM]
    CAP -- RGB888 --> RSZ[IMG-RSZ<br/>Resizer]
    RSZ -- input tensor --> ACC[(Accelerator<br/>input buffer)]
    CFGIMG[(Configuration<br/>image)] -. crop / scale .-> RSZ
    FB -- pixels --> OUT[IMG-OUT<br/>Video Output]
    OUT -- frame as video stream --> OBJ[Object Detection<br/>overlay]
    OBJ -- annotated video stream --> OUT
    OUT -- TMDS --> DISP[Display]
    CLK[Control Unit<br/>clock divider] -. XCLK, clk_pix, clk_disp .-> OUT

    classDef external fill:#fde68a,stroke:#b45309,color:#000
    class CAM,ACC,CFGIMG,OBJ,DISP,CLK external
```

Highlighted boxes are outside the I/O Image Processing module.

## Baseline Assumptions
These assumptions hold until the open decisions below are closed. Every number derived from them is marked so it can be updated in one place.

- **Camera:** an OV7670 or OV5640-class sensor within the $20 budget, outputting 640×480 RGB565 at 30 fps over DVP.
- **Stored frames:** 320×240 RGB332, three buffers (1.84 Mbit of BRAM), upscaled 2× to the 640×480 display (OD-2).
- **Display:** any HDMI/DVI monitor that accepts 640×480 at 59.94 Hz (`clk_pix` = 25.175 MHz). IMG-OUT owns the display mode (OD-5); Object Detection's overlay follows whatever timing it receives, up to 74.25 MHz.
- **Accelerator input:** W<sub>in</sub> × H<sub>in</sub> × 3 channels at 8 bits per channel. The exact resolution is TBD and depends on the network chosen.

## System-Level Requirements

### Functional
- The module shall configure the camera sensor automatically after reset, with no software processor involved.
- The module shall capture complete frames from the camera and convert them to an internal RGB888 pixel format.
- The module shall store frames in on-chip BRAM at 320×240 RGB332, downscaled 2× from the captured frame and upscaled 2× for display. Frames shall not use Memory Management or external DRAM.
- The module shall provide every captured frame to the Image Resizer. Frames the accelerator cannot accept shall be dropped whole, never truncated.
- The module shall produce a continuous, standards-compliant video signal on the display output, including when no new camera frame or detection result is available.
- The module shall give the Object Detection module each complete outgoing frame as a video stream (RGB888, HSYNC, VSYNC, DE), and shall display the annotated stream it returns.
- The resizer's crop/letterbox and scale settings shall come from the same configuration image that Object Detection uses to map boxes back to display coordinates, so the two always agree.
- The module shall tag each frame with a frame ID that follows it through the resizer and the frame buffer, so glass-to-glass latency can be measured. The frame ID is not sent to the overlay.

### Performance
- The input path shall sustain the camera's full frame rate (≥ 30 fps baseline) with zero dropped pixels under nominal operation. On overflow, the frame shall be dropped whole and counted.
- The output path shall sustain the display refresh rate (59.94 Hz) with zero underflows.
- Latency from the last pixel of a frame leaving the camera to the last pixel of its input tensor being available to the accelerator shall be ≤ TBD µs. Target: ≤ 1 ms beyond the frame time.
- The module's contribution to glass-to-glass latency shall be measurable with on-chip timestamp counters, to support the benchmarking deliverable.

### Clocks
- The module shall use these clock domains, named as in the top-level naming scheme:

| Clock | Source | Baseline | Used by |
|-------|--------|----------|---------|
| `pclk` | Camera DVP output (2 × pixel rate) | 24 MHz | IMG-CAP write side |
| `clk_sys` | FPGA oscillator | 100 MHz | IMG-CFG, IMG-CAP read side, IMG-FB write side, IMG-RSZ |
| `clk_pix` | Control Unit clock divider | 25.175 MHz | IMG-FB read side, IMG-OUT, overlay |
| `clk_disp` | Control Unit clock divider (5 × `clk_pix`) | 125.875 MHz, both edges | IMG-OUT serializers |

- `pclk` is generated by the camera, so it is not the same clock as the display's `clk_pix`, even though both are pixel clocks.
- The camera's reference clock XCLK (24 MHz) shall come from the Control Unit's clock divider.
- Every crossing between those domains shall use a documented, verified CDC structure: an async FIFO, a dual-clock BRAM, or a handshake synchronizer.

### Reset
- `rst` is active-high, asserted asynchronously and released synchronously in each clock domain, until the team-wide definition is set in `top_level.md`.
- Every sub-module document defines its outputs while `rst` is asserted.
- The video path (IMG-FB read side and IMG-OUT) shall reset on `rst` only, never on pipeline stage resets or stalls, so the display is not blanked by an accelerator reset.

### Resource Budget (parametric, no hardware assumed)
Usage is computed only from resolution, pixel format and clocks. No camera, FPGA, memory or display chip is assumed, so these numbers are what any implementation has to store, move and compute. Logic (gates or LUTs) depends on the target technology and is not estimated; it comes from synthesis once a target is chosen.

#### Parameters

| Symbol | Meaning | Example |
|--------|---------|---------|
| W × H | Frame resolution (input and displayed) | 640 × 480 |
| W<sub>s</sub> × H<sub>s</sub> | Stored frame resolution (W/2 × H/2) | 320 × 240 |
| b | Bits per captured pixel (RGB565 = 16, RGB888 = 24) | 16 or 24 |
| b<sub>s</sub> | Bits per stored pixel (RGB332 = 8, RGB444 = 12, RGB565 = 16) | 8 |
| C, b<sub>c</sub> | Colour channels, bits per channel inside the pipeline | 3, 8 |
| F<sub>in</sub> | Input frame rate | 30 fps |
| f<sub>in</sub> | Input pixel rate (peak pixels/s within a line); `pclk` = 2 · f<sub>in</sub> | 12 MHz |
| f<sub>sys</sub> | System clock | 100 MHz |
| F<sub>out</sub> | Display refresh rate | 59.94 Hz |
| H<sub>tot</sub> × V<sub>tot</sub> | Display frame size including blanking | 800 × 525 |
| s | Serial bits per channel symbol (TMDS = 10) | 10 |
| N<sub>buf</sub> | Frames stored | 3 |
| L | FIFO depth, in lines | 1 |
| W<sub>c</sub> | Resizer crop width | 640 |
| W<sub>t</sub> × H<sub>t</sub> | Accelerator input resolution | 224 × 224 |
| w<sub>id</sub>, w<sub>ts</sub> | Frame ID and timestamp widths | 8, 32 |

#### Formulas

| Quantity | Formula |
|----------|---------|
| Stored frame size | S = W<sub>s</sub> · H<sub>s</sub> · b<sub>s</sub> bits |
| Frame storage (BRAM) | N<sub>buf</sub> · S |
| Downscale line buffer (2×2 average) | W<sub>s</sub> · (b + C) bits |
| Average input pixel rate | R<sub>in</sub> = W · H · F<sub>in</sub> |
| Display pixel clock | f<sub>pix</sub> = H<sub>tot</sub> · V<sub>tot</sub> · F<sub>out</sub> |
| FIFO depth | D = 2<sup>⌈log₂(L · W)⌉</sup> (power of two for Gray-code pointers) |
| FIFO storage | D · (b + 2) bits (pixel + start-of-frame + end-of-line) |
| Async FIFO control registers | 8n, where n = log₂D + 1 (binary + Gray pointer on each side, 2-stage synchronizers each way) |
| Stall a FIFO absorbs | D ÷ (pixel rate on its fill side) |
| Line buffer (bilinear) | W<sub>c</sub> · C · b<sub>c</sub> bits |
| Multipliers (bilinear) | 2 · C, each (b<sub>c</sub> + 1) × b<sub>c</sub> bits |
| Input tensor | W<sub>t</sub> · H<sub>t</sub> · C · b<sub>c</sub> bits |
| Serial lane rate | s · f<sub>pix</sub>, on C + 1 lanes (data + clock) |
| Counter for a range of N | ⌈log₂N⌉ bits |

**Clock constraints:**
- f<sub>in</sub> ≥ R<sub>in</sub>, so a whole frame fits in one frame time: 12 MHz ≥ 9.22 Mpixel/s. `pclk` = 2 · f<sub>in</sub> = 24 MHz, since the camera sends two bytes per pixel.
- f<sub>sys</sub> ≥ f<sub>in</sub>, since capture and the resizer process one pixel per clock: 100 MHz ≥ 12 MHz.
- H<sub>tot</sub> ≥ W and V<sub>tot</sub> ≥ H; f<sub>pix</sub> = 800 × 525 × 59.94 = 25.175 MHz (VESA 640×480@60).
- Serial clock = s · f<sub>pix</sub> = 251.75 MHz (125.875 MHz if both clock edges are used).

#### Usage (worked example, 640 × 480 captured, 320 × 240 RGB332 stored)

| Quantity | RGB565 (b = 16) | RGB888 (b = 24) |
|----------|-----------------|-----------------|
| Stored frame size (320 × 240 RGB332) | 614,400 bits (76,800 B) | 614,400 bits (76,800 B) |
| Frame storage (3 frames, BRAM) | 1.84 Mbit (230 KB) | 1.84 Mbit (230 KB) |
| FIFO storage (1 FIFO × 1,024 entries, IMG-CAP) | 18,432 bits | 26,624 bits |
| Line buffer (IMG-RSZ) | 15,360 bits | 15,360 bits |
| Downscale line buffer (IMG-FB) | 6,080 bits | 8,640 bits |
| Camera config ROM (if used) | 4,096 bits | 4,096 bits |
| **Buffer memory total** | **43,968 bits (43 Kbit)** | **54,720 bits (53 Kbit)** |
| **Register bits** (see roll-up) | **~1,085** | **~1,109** |
| Multipliers | 6 × (9 × 8 bit) | 6 × (9 × 8 bit) |
| Multiply rate | ≤ 55.3 M/s average, ≤ 72 M/s peak | same |
| Input tensor (224 × 224) | 1,204,224 bits (150,528 B), 36.1 Mbit/s at 30 fps | same |
| Display output | 4 lanes × 251.75 Mbit/s = 1.007 Gbit/s | same |

Frame storage is the only quantity in the Mbit range, roughly 42× the buffer memory. Storing 320×240 RGB332 instead of 640×480 RGB565 cuts it 8×, from 14.7 Mbit to 1.84 Mbit (OD-2). Other options are listed in [frame_buffer.md](frame_buffer.md#resource-budget).

**Register bit roll-up** (datapath, counters and FIFO control only; control FSMs and handshake glue depend on implementation and are not counted):

| Sub-module | RGB565 | RGB888 | Driven by |
|------------|--------|--------|-----------|
| [IMG-CFG](cam_config.md) (if used) | 73 | 73 | Register table size, f<sub>sys</sub> |
| [IMG-CAP](input_capture.md) | 217 | 233 | b, W, H, FIFO depth |
| [IMG-FB](frame_buffer.md) | 157 | 165 | N<sub>buf</sub>, W<sub>s</sub>, H<sub>s</sub>, b |
| [IMG-RSZ](resizer.md) | 422 | 422 | C, b<sub>c</sub>, W<sub>c</sub> (works on internal RGB888) |
| [IMG-OUT](video_output.md) | 216 | 216 | H<sub>tot</sub>, V<sub>tot</sub>, C, s |
| **Total** | **1,085** | **1,109** | |

Add a margin when these become limits; the bilinear datapath and FIFO control are counted exactly, but control logic is not. Replace the numbers with post-synthesis results as RTL lands.

### Interfaces
- All streaming interfaces between sub-modules, and to the accelerator, shall use a single-cycle valid/ready handshake with start-of-frame and end-of-line sideband signals, in the style of AXI4-Stream (`tvalid`, `tready`, `tdata`, `tuser`=SOF, `tlast`=EOL). A value transfers on every `clk_sys` cycle where both valid and ready are HI. The 4-phase request/acknowledge handshake is not used for pixel or tensor streams.
- The video stream to and from Object Detection is fixed-rate and uses HSYNC, VSYNC and DE instead of valid/ready.
- Input Capture shall never back-pressure the camera, and the resizer shall never back-pressure Input Capture.
- The display output path shall never apply back-pressure upstream into a fixed-rate source. Rate mismatch is absorbed only by the frame buffer.

| Peer module | Direction | Interface | Notes |
|-------------|-----------|-----------|-------|
| Digital Logic Control | CU → IMG | Async FIFO synchronizer (`pclk` → `clk_sys`) | Built and verified by the Control Unit, instantiated in IMG-CAP |
| Digital Logic Control | CU → IMG | XCLK, `clk_pix`, `clk_disp` from the clock divider; `rst` | |
| Digital Logic Control | IMG → CU, CU → IMG | Input tensor stream to the accelerator input buffer; `in_buf_free` in, `tensor_done` out | Defined in [resizer.md](resizer.md#signals); drives the frame-drop decision |
| Digital Logic Optimization | IMG → DLO | Input tensor, unsigned 8-bit RGB | Quantization/zero-point handled downstream |
| Object Detection/Classification | IMG → OD, OD → IMG | Frame as a video stream (`vid_in_*`); annotated stream back (`vid_out_*`) | Overlay sits inline inside IMG-OUT, fixed 4-cycle delay |
| Object Detection/Classification | Loader → IMG | Configuration interface (`cfg_wr`, `cfg_addr`, `cfg_data`, `cfg_done`) | Crop/letterbox and scale settings for IMG-RSZ |
| Top level | pins | Camera DVP + SCCB + XCLK + reset/PWDN, 4 TMDS pairs, `ovl_bypass` | To be added to the top-level port list |

### Verification
- Every sub-module shall have a block-level testbench that compares its output bit-exactly against a software (Python) reference model, as required by the project deliverables.
- A shared Python reference pipeline shall cover image file → camera bytes → capture → resize → tensor, and capture → 2× downscale → RGB332 → 2× upscale → display frame. It shall be reusable as the stimulus/golden generator for the integrated design-level testbench.
- The module shall be demonstrated on the FPGA as a camera-to-display passthrough before integration with the accelerator.

## Open Decisions
| ID | Decision | Options | Needed by |
|----|----------|---------|-----------|
| OD-1 | Camera and input PHY | (a) OV7670 DVP: cheapest, simplest, VGA only. (b) OV5640 DVP. (c) MIPI CSI-2 camera: a true serial input, but needs D-PHY-capable I/O or a resistor network, and adds much more complexity | Milestone 1 (board choice) |
| OD-2 | Frame storage size in BRAM | Storage is on-chip BRAM (decided). Three 640×480 RGB565 frames are 14.7 Mbit, more BRAM than low- and mid-range FPGAs have. Baseline (decided): three 320×240 RGB332 frames (1.84 Mbit), downscaled 2× on write and upscaled 2× on output. Still to confirm: the chosen board's BRAM fits it, and RGB332 banding is acceptable (fallback: 320×240 RGB565, 3.7 Mbit) | Milestone 1 (board choice) |
| OD-3 | Box/frame alignment | (a) Draw boxes from frame N onto frame N+k (simple, visible lag). (b) Delay display by the inference latency so boxes align (needs more frame buffers) | Milestone 1, jointly with Object Detection |
| OD-4 | Accelerator input resolution and layout | Resolution (e.g. 96², 160², 224², 416²), HWC vs CHW, and where the tensor is stored | Milestone 1, jointly with DLO and Digital Logic Control |
| OD-5 | Display standard | 640×480@59.94 baseline vs 1280×720@60 stretch; DVI-only vs HDMI | Milestone 1 |

## Research Tasks (Phase 1)
- **Component investigation:** compare candidate cameras on interface, resolution, cost, and documentation, and compare candidate FPGA boards on HDMI port, camera header, BRAM capacity, and SerDes primitives. Outcome: close OD-1, OD-2, and OD-5.
- **Algorithm study:** compare nearest-neighbour, bilinear, and box-filter/area downscaling on accuracy impact (run the chosen network on each), logic/multiplier/memory cost, and latency. Outcome: the IMG-RSZ algorithm choice.
- **Literature:** review AlAli et al. [3] and similar papers on FPGA image-processing pipelines, and the DVI 1.0 spec for TMDS encoding.
