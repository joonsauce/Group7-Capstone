# Camera Configuration Requirements

Parent: [I/O Image Processing](img_processing.md)

Configures the camera sensor's registers over SCCB after reset, so no software processor is needed.

## References
- [SCCB Specification](https://people.ece.cornell.edu/land/courses/ece4760/FinalProjects/f2021/jfw225_aei23_dsb298/jfw225_aei23_dsb298/SCCBSpec_AN.pdf)

## Interfaces
- **Inputs:** `clk_sys`, `rst`, `start`
- **Outputs:** `cam_cfg_done`, `error`, SCCB clock/data (`sio_c`, `sio_d`), camera reset/power-down pins

## Requirements
- The module shall implement an SCCB master that can write and read sensor registers.
- The module shall load the register settings from a ROM file, so settings can change without editing RTL.
- The camera's reference clock XCLK (24 MHz) comes from the Control Unit's clock divider and shall be running before this module releases the camera from reset.
- The module shall power up and reset the camera, then wait the datasheet-specified time before configuring it.
- The module shall configure the camera for 640×480, RGB565, 30 fps.
- The module shall assert `cam_cfg_done` when configuration is complete. Input Capture shall not accept frames until `cam_cfg_done` is asserted.
- The module shall assert `error` if the camera does not acknowledge a transfer.
- The SCCB clock shall be ≤ 100 kHz.

## Reset Behavior
- When `rst` is asserted, `cam_cfg_done` and `error` shall be LO, the SCCB lines shall be released (idle HI), and the camera shall be held in reset.
- After `rst` is released, the module shall restart the power-up sequence and reconfigure the camera from the first ROM entry.

## Resource Budget
Only needed if the input source must be configured over a serial register bus. Parameters and rules are in the [parent](img_processing.md#resource-budget-parametric-no-hardware-assumed); this block adds N<sub>reg</sub> (register writes), w<sub>reg</sub> (bits per table entry), f<sub>scl</sub> (bus clock) and t<sub>wait</sub> (power-up wait).

| Item | Formula | Example (N<sub>reg</sub> = 256, w<sub>reg</sub> = 16, f<sub>scl</sub> = 100 kHz, t<sub>wait</sub> = 300 ms, f<sub>sys</sub> = 100 MHz) |
|------|---------|---------|
| Register table (memory) | N<sub>reg</sub> · w<sub>reg</sub> bits | 4,096 bits |
| Bus clock divider | ⌈log₂(f<sub>sys</sub> ÷ 4f<sub>scl</sub>)⌉ | 8 bits (count to 250) |
| TX + RX shift registers | 2 × 8 | 16 bits |
| Table address | ⌈log₂N<sub>reg</sub>⌉ | 8 bits |
| Table data register | w<sub>reg</sub> | 16 bits |
| Power-up wait counter | ⌈log₂(f<sub>sys</sub> · t<sub>wait</sub>)⌉ | 25 bits |
| **Register bits** | | **73** |
| **Memory** | | **4,096 bits** |

- A 16-bit register address doubles the address field: w<sub>reg</sub> = 24 → 6,144 bits and 81 register bits.
- Doubling f<sub>sys</sub> adds 1 bit each to the divider and the wait counter.

## Verification
- A testbench with an SCCB slave model that checks every register write matches the ROM.
- On hardware: read the camera's product ID register as the first bring-up check.
