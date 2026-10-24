# Frame Buffer Requirements

Parent: [I/O Image Processing](img_processing.md)

Stores captured frames so the display can read them at its own refresh rate while the camera writes at 30 fps.

## References
- [Clock Domain Crossing (CDC)](https://anysilicon.com/clock-domain-crossing-cdc/)

## Sizing
- One 640×480 RGB565 (16 bits) frame = 614 KB (4.9 Mbit)
- Three frames = 14.7 Mbit (1.84 MB). Where they are stored is decided by OD-2; other formats and frame counts are in the [Resource Budget](#resource-budget)

## Interfaces
- **Inputs:** pixel stream from Input Capture, read data from Memory Management
- **Outputs:** pixel stream to Video Output (display clock domain), memory read/write requests, frame ID of the frame being displayed

## Requirements
- The module shall use at least three buffers, so the camera and display never access the same buffer at once.
- At the start of each display frame, the module shall display the newest complete frame.
- If no new frame is ready, the module shall display the previous frame again.
- The module shall keep each frame's ID with the stored frame.
- The module shall read from memory far enough ahead that Video Output never runs out of pixels.

## Resource Budget
Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed).

**Frame storage and bandwidth:**

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| One frame | S = W · H · b | 4,915,200 bits (614,400 B) | 7,372,800 bits (921,600 B) |
| Frame storage | N<sub>buf</sub> · S | 14.7 Mbit (1.84 MB) | 22.1 Mbit (2.76 MB) |
| Write bandwidth | S · F<sub>in</sub> | 147.5 Mbit/s (18.4 MB/s) | 221.2 Mbit/s (27.6 MB/s) |
| Read bandwidth | S · F<sub>out</sub> | 294.9 Mbit/s (36.9 MB/s) | 442.4 Mbit/s (55.3 MB/s) |
| **Total bandwidth** | S · (F<sub>in</sub> + F<sub>out</sub>) | **442.4 Mbit/s (55.3 MB/s)** | **663.6 Mbit/s (82.9 MB/s)** |

**Logic around the storage:**

| Item | Formula | RGB565 | RGB888 |
|------|---------|--------|--------|
| Write + read FIFO control | 2 × 8n | 176 | 176 |
| Write + read address counters | 2 × ⌈log₂(N<sub>buf</sub> · S ÷ 8)⌉ (byte address) | 42 | 44 |
| Buffer indices (write, display, newest) | 3 × ⌈log₂N<sub>buf</sub>⌉ | 6 | 6 |
| Stored frame IDs | N<sub>buf</sub> · w<sub>id</sub> | 24 | 24 |
| Output register | b + 2 | 18 | 26 |
| **Register bits** | | **266** | **276** |
| FIFO storage (memory) | 2 · D · (b + 2) | **36,864 bits** | **53,248 bits** |

- **Each extra stored frame** (OD-3) adds S bits of storage and w<sub>id</sub> + a few index bits, but no bandwidth.
- **FIFO stall absorbed:** write side D ÷ f<sub>in</sub> ≈ 85 µs; read side D ÷ f<sub>pix</sub> = 1,024 ÷ 25.2 MHz ≈ 41 µs. Raise L to absorb longer memory stalls (each extra line doubles D once it crosses a power of two).

## Verification
- A testbench with a memory model that adds random delay.
- Test the camera at 30 fps against the display at 60 Hz, and with the camera stopped.
- Check that the display never reads the buffer being written.

## Open Questions
- How many frames should be stored? This depends on OD-3 (box/frame alignment).
