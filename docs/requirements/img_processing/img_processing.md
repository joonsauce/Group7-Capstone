# I/O Image Processing Module Requirements

This module moves image data between the outside world and the accelerator. It configures and captures frames from the camera, buffers them, resizes a copy to the accelerator core's input resolution, and serializes the annotated video stream out to a display.

## Key Terms
- **SerDes**: Serializer/Deserializer
- **DVP**: Digital Video Port. A parallel camera interface made up of an 8–10 bit data bus, PCLK, HREF, and VSYNC
- **SCCB**: Serial Camera Control Bus. OmniVision's I²C-compatible register-configuration bus (https://people.ece.cornell.edu/land/courses/ece4760/FinalProjects/f2021/jfw225_aei23_dsb298/jfw225_aei23_dsb298/SCCBSpec_AN.pdf)
- **TMDS**: Transition-Minimized Differential Signalling. The physical layer used by DVI/HDMI (https://scienceinsights.org/what-is-tmds-the-signal-behind-hdmi-and-dvi/)
- **CDC**: Clock Domain Crossing (https://anysilicon.com/clock-domain-crossing-cdc/)
- **Input tensor**: the resized frame in the layout the accelerator core consumes
- **Frame**: one complete image. A *partial frame* is never a valid unit of transfer

## Scope
**In scope:** camera register configuration, pixel capture and deserialization, colour-format conversion, frame buffering, resizing/cropping to the accelerator input, display timing generation, TMDS encoding and output serialization.

**Out of scope:** quantization of the input tensor (Digital Logic Optimization), drawing bounding boxes and labels (Object Detection/Classification), and arbitration of shared external memory (Memory Management). This module exposes the interfaces those modules plug into.

## Sub-modules

| ID | Sub-module | Summary | Requirements |
|----|------------|---------|--------------|
| IMG-CFG | Camera Configuration | SCCB master and register ROM that bring the sensor up at reset | [cam_config.md](cam_config.md) |
| IMG-CAP | Input Capture | Camera interface, deserialization, format conversion, CDC into the system clock | [input_capture.md](input_capture.md) |
| IMG-FB  | Frame Buffer | Multi-buffered frame storage that decouples camera rate from display rate | [frame_buffer.md](frame_buffer.md) |
| IMG-RSZ | Image Resizer | Crop/scale to the accelerator input resolution and emit the input tensor | [resizer.md](resizer.md) |
| IMG-OUT | Video Output | Display timing, overlay hook, TMDS encoding and output serializer | [video_output.md](video_output.md) |

```mermaid
flowchart LR
    CAM[Camera sensor] -- DVP / MIPI --> CAP[IMG-CAP<br/>Input Capture]
    CFG[IMG-CFG<br/>Camera Config] -- SCCB --> CAM
    CAP -- pixel stream --> FB[IMG-FB<br/>Frame Buffer]
    CAP -- pixel stream --> RSZ[IMG-RSZ<br/>Resizer]
    RSZ -- input tensor --> ACC[(Accelerator core)]
    ACC -- detections --> OBJ[Object Detection<br/>overlay]
    FB -- frame read --> OUT[IMG-OUT<br/>Video Output]
    OBJ -- overlay --> OUT
    OUT -- TMDS --> DISP[Display]
    FB <-. frame storage .-> MEM[Memory Management]

    classDef external fill:#fde68a,stroke:#b45309,color:#000
    class CAM,ACC,OBJ,DISP,MEM external
```

Highlighted boxes are outside the I/O Image Processing module.

## Baseline Assumptions
These assumptions hold until the open decisions below are closed. Every number derived from them is marked so it can be updated in one place.

- **Camera:** an OV7670 or OV5640-class sensor within the $20 budget, outputting 640×480 RGB565 at 30 fps over DVP.
- **Display:** anyone's HDMI compatible monitor that matches the CLK requirements outlined by obj. detection module
- **Accelerator input:** W<sub>in</sub> × H<sub>in</sub> × 3 channels at 8 bits per channel. The exact resolution is TBD and depends on the network chosen.

## System-Level Requirements

### Functional
- The module shall configure the camera sensor automatically after reset, with no software processor involved.
- The module shall capture complete frames from the camera and convert them to an internal RGB888 pixel format.
- The module shall provide every captured frame to the Image Resizer. Frames the accelerator cannot accept shall be dropped whole, never truncated.
- The module shall produce a continuous, standards-compliant video signal on the display output, including when no new camera frame or detection result is available.
- The module shall give the Object Detection module per-pixel access to the outgoing stream (pixel value, x, y, frame ID) so it can draw overlays.
- The module shall publish the crop offset and scale factors used by the resizer, so bounding boxes in accelerator coordinates can be mapped back to display coordinates.
- The module shall tag each frame with a frame ID that follows it through the resizer, the accelerator, and the output, so detections are drawn on the frame they were computed from (subject to OD-3).

### Performance
- The input path shall sustain the camera's full frame rate (≥ 30 fps baseline) with zero dropped pixels.
- The output path shall sustain the display refresh rate (60 Hz) with zero underflows.
- Latency from the last pixel of a frame leaving the camera to the last pixel of its input tensor being available to the accelerator shall be ≤ TBD µs. Target: ≤ 1 ms beyond the frame time.
- The module's contribution to glass-to-glass latency shall be measurable with on-chip timestamp counters, to support the benchmarking deliverable.

### Clocks
- The module shall operate across at least these clock domains: the camera pixel clock, the system/inference clock, the display pixel clock, and the TMDS serial clock (5× the pixel clock, DDR).
- Every crossing between those domains shall use a documented, verified CDC structure: an async FIFO or a handshake synchronizer.
- The module shall generate the camera's reference clock (XCLK, typically 24 MHz) from an on-chip PLL.

### Resource Budget (parametric, no hardware assumed)
Usage is computed only from resolution, pixel format and clocks. No camera, FPGA, memory or display chip is assumed, so these numbers are what any implementation has to store, move and compute. Logic (gates or LUTs) depends on the target technology and is not estimated; it comes from synthesis once a target is chosen.

#### Parameters

| Symbol | Meaning | Example |
|--------|---------|---------|
| W × H | Frame resolution (input, stored and displayed) | 640 × 480 |
| b | Bits per stored pixel (RGB444 = 12, RGB565 = 16, RGB666 = 18, RGB888 = 24) | 16 or 24 |
| C, b<sub>c</sub> | Colour channels, bits per channel inside the pipeline | 3, 8 |
| F<sub>in</sub> | Input frame rate | 30 fps |
| f<sub>in</sub> | Input pixel clock (peak pixels/s within a line) | 12 MHz |
| f<sub>sys</sub> | System clock | 100 MHz |
| F<sub>out</sub> | Display refresh rate | 60 Hz |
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
| Frame size | S = W · H · b bits |
| Frame storage | N<sub>buf</sub> · S |
| Average input pixel rate | R<sub>in</sub> = W · H · F<sub>in</sub> |
| Frame buffer write / read bandwidth | S · F<sub>in</sub> / S · F<sub>out</sub> |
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
- f<sub>in</sub> ≥ R<sub>in</sub>, so a whole frame fits in one frame time: 12 MHz ≥ 9.22 Mpixel/s.
- f<sub>sys</sub> ≥ f<sub>in</sub>, since capture and the resizer process one pixel per clock: 100 MHz ≥ 12 MHz.
- H<sub>tot</sub> ≥ W and V<sub>tot</sub> ≥ H; f<sub>pix</sub> = 800 × 525 × 60 = 25.2 MHz.
- Serial clock = s · f<sub>pix</sub> = 252 MHz (126 MHz if both clock edges are used).

#### Usage (worked example, 640 × 480)

| Quantity | RGB565 (b = 16) | RGB888 (b = 24) |
|----------|-----------------|-----------------|
| Frame size | 4,915,200 bits (614,400 B) | 7,372,800 bits (921,600 B) |
| Frame storage (3 frames) | 14.7 Mbit (1.84 MB) | 22.1 Mbit (2.76 MB) |
| Frame buffer write (30 fps) | 147.5 Mbit/s (18.4 MB/s) | 221.2 Mbit/s (27.6 MB/s) |
| Frame buffer read (60 Hz) | 294.9 Mbit/s (36.9 MB/s) | 442.4 Mbit/s (55.3 MB/s) |
| **Frame buffer total** | **442.4 Mbit/s (55.3 MB/s)** | **663.6 Mbit/s (82.9 MB/s)** |
| FIFO storage (3 FIFOs × 1,024 entries) | 55,296 bits | 79,872 bits |
| Line buffer | 15,360 bits | 15,360 bits |
| Camera config ROM (if used) | 4,096 bits | 4,096 bits |
| **Buffer memory total** | **74,752 bits (73 Kbit)** | **99,328 bits (97 Kbit)** |
| **Register bits** (see roll-up) | **~1,160** | **~1,185** |
| Multipliers | 6 × (9 × 8 bit) | 6 × (9 × 8 bit) |
| Multiply rate | ≤ 55.3 M/s average, ≤ 72 M/s peak | same |
| Input tensor (224 × 224) | 1,204,224 bits (150,528 B), 36.1 Mbit/s at 30 fps | same |
| Display output | 4 lanes × 252 Mbit/s = 1.01 Gbit/s | same |

Frame storage is the only quantity in the Mbit range. It is ~200× the buffer memory, and it is what decides between on-chip and external memory (OD-2).

**Register bit roll-up** (datapath, counters and FIFO control only; control FSMs and handshake glue depend on implementation and are not counted):

| Sub-module | RGB565 | RGB888 | Driven by |
|------------|--------|--------|-----------|
| [IMG-CFG](cam_config.md) (if used) | 73 | 73 | Register table size, f<sub>sys</sub> |
| [IMG-CAP](input_capture.md) | 191 | 199 | b, W, H, FIFO depth |
| [IMG-FB](frame_buffer.md) | 266 | 276 | b, N<sub>buf</sub>, frame size |
| [IMG-RSZ](resizer.md) | 414 | 414 | C, b<sub>c</sub>, W<sub>c</sub> (works on internal RGB888) |
| [IMG-OUT](video_output.md) | 215 | 223 | H<sub>tot</sub>, V<sub>tot</sub>, C, s |
| **Total** | **1,159** | **1,185** | |

Add a margin when these become limits; the bilinear datapath and FIFO control are counted exactly, but control logic is not. Replace the numbers with post-synthesis results as RTL lands.

### Interfaces
- All streaming interfaces between sub-modules, and to other modules, shall use a valid/ready handshake with start-of-frame and end-of-line sideband signals, in the style of AXI4-Stream (`tvalid`, `tready`, `tdata`, `tuser`=SOF, `tlast`=EOL). The handshake shall align with the Digital Logic Control module's request/acknowledge convention.
- The display output path shall never apply back-pressure upstream into a fixed-rate source. Rate mismatch is absorbed only by the frame buffer.

| Peer module | Direction | Interface | Notes |
|-------------|-----------|-----------|-------|
| Memory Management | IMG → MEM, MEM → IMG | Memory read/write requests | Frame buffer storage; input tensor write (if the tensor lives in shared RAM) |
| Digital Logic Optimization | IMG → DLO | Input tensor stream, uint8 RGB | Quantization/zero-point handled downstream |
| Digital Logic Control | ↔ | Frame-ready / accelerator-busy handshake | Drives the frame-drop decision |
| Object Detection/Classification | IMG → OD, OD → IMG | Pixel + (x, y, frame ID) out; modified pixel back | Overlay hook inside IMG-OUT; crop/scale parameters |

### Verification
- Every sub-module shall have a block-level testbench that compares its output bit-exactly against a software (Python) reference model, as required by the project deliverables.
- A shared Python reference pipeline shall cover image file → camera bytes → capture → resize → tensor. It shall be reusable as the stimulus/golden generator for the integrated design-level testbench.
- The module shall be demonstrated on the FPGA as a camera-to-display passthrough before integration with the accelerator.

## Open Decisions
| ID | Decision | Options | Needed by |
|----|----------|---------|-----------|
| OD-1 | Camera and input PHY | (a) OV7670 DVP: cheapest, simplest, VGA only. (b) OV5640 DVP. (c) MIPI CSI-2 camera: a true serial input, but needs D-PHY-capable I/O or a resistor network, and adds much more complexity | Milestone 1 (board choice) |
| OD-2 | Frame storage location | One 640×480 RGB565 frame is 4.9 Mbit and three are 14.7 Mbit, more on-chip memory than low- and mid-range FPGAs have. Multi-buffering needs external DDR/SDRAM *or* a reduced display resolution (320×240 = 1.2 Mbit per frame) | Milestone 1 (board choice) |
| OD-3 | Box/frame alignment | (a) Draw boxes from frame N onto frame N+k (simple, visible lag). (b) Delay display by the inference latency so boxes align (needs more frame buffers) | Milestone 1, jointly with Object Detection |
| OD-4 | Accelerator input resolution and layout | Resolution (e.g. 96², 160², 224², 416²), HWC vs CHW, and where the tensor is stored | Milestone 1, jointly with DLO and Memory Management |
| OD-5 | Display standard | 640×480@60 baseline vs 1280×720@60 stretch; DVI-only vs HDMI | Milestone 1 |

## Research Tasks (Phase 1)
- **Component investigation:** compare candidate cameras on interface, resolution, cost, and documentation, and compare candidate FPGA boards on HDMI port, camera header, external RAM, and SerDes primitives. Outcome: close OD-1, OD-2, and OD-5.
- **Algorithm study:** compare nearest-neighbour, bilinear, and box-filter/area downscaling on accuracy impact (run the chosen network on each), logic/multiplier/memory cost, and latency. Outcome: the IMG-RSZ algorithm choice.
- **Literature:** review AlAli et al. [3] and similar papers on FPGA image-processing pipelines, and the DVI 1.0 spec for TMDS encoding.
