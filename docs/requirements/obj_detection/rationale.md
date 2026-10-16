# Object Detection Module Design Rationale

This page explains where the suggested values for the object detection requirements come from.

## Resource Budget

| Resource | Suggested limit | Main reason |
| --- | --- | --- |
| Flip-flops | 4,000 | Mostly the two stored result sets in the overlay renderer |
| LUTs | 6,000 | Mostly comparators: checking each pixel against every box, and comparing boxes in NMS |
| DSP slices | 10 | About 5 multiplies are needed, leaving room for changes |
| Block RAM | 6 BRAM18 | 4 needed: an input buffer and lookup tables in the box decoder, plus 2 ROMs in the overlay renderer |

The budget is small because inference uses most of the FPGA. For example, a YOLOv2 accelerator on an XC7Z020 used 49% of the LUTs, 70% of the block RAM and 57% of the DSP slices [1], and in a low-power object detection contest, FPGA entries using 8- or 16-bit parameters used close to 90% of the DSP slices [2].

For scale, on an XC7A35T (one of the smallest likely devices), this budget is about 10% of the flip-flops, 29% of the LUTs, 11% of the DSP slices and 6% of the block RAM [3]. Each DSP slice has a 25 × 18 multiplier, so each fixed-point multiply uses one slice [3].

These are estimates, and will be replaced with synthesis results once there is a first build.

## Suggested Values

| Value | Suggestion | Reason |
| --- | --- | --- |
| Maximum detections per frame | 16 | Default in MathWorks' FPGA YOLO post-processing block [4] |
| Confidence threshold | 0.5 | Same block's default [4] |
| IoU threshold | 0.5 | Same block's default [4] |

## Clocks

The pixel clock depends on the output resolution:

| Output mode | Pixel clock |
| --- | --- |
| 640×480 at 60 Hz | 25.175 MHz [5] |
| 1280×720 at 60 Hz | 74.25 MHz [6] |

Designing for 74.25 MHz covers both.

## Known Limitation

Inference is slower than the display, so boxes trail moving objects by a few frames. Tracking with motion prediction could fix this later.

## References

[1] H. Kim and T.-K. Kim, "Design and implementation of a YOLOv2 accelerator on a Zynq-7000 FPGA," *Sensors*, vol. 25, no. 20, Art. no. 6359, Oct. 2025, doi: 10.3390/s25206359.

[2] X. Xu et al., "DAC-SDC low power object detection challenge for UAV applications," *IEEE Trans. Pattern Anal. Mach. Intell.*, vol. 43, no. 2, pp. 392–403, Feb. 2021, doi: 10.1109/TPAMI.2019.2932429.

[3] Xilinx, Inc., "7 Series FPGAs Data Sheet: Overview," DS180 (v2.6.1), Sep. 8, 2020. [Online]. Available: https://docs.amd.com/v/u/en-US/ds180_7Series_Overview

[4] The MathWorks, Inc., "YOLO Postprocessing," Vision HDL Toolbox Documentation, R2026b. Accessed: Oct. 16, 2026. [Online]. Available: https://www.mathworks.com/help/visionhdl/ref/yolopostprocessing.html

[5] S. A. Edwards, "Video," lecture slides, CSEE W4840, Columbia Univ., New York, NY, USA, Spring 2013. Accessed: Oct. 16, 2026. [Online]. Available: https://www.cs.columbia.edu/~sedwards/classes/2013/4840/video.pdf

[6] BlackBerry QNX, "Setting timing parameters," in *OpenWF Configuration Developer's Guide*, Graphics and Screen 4.0, QNX OS 8.0. Accessed: Oct. 16, 2026. [Online]. Available: https://qnx.com/developers/docs/8.0/com.qnx.doc.screen.wfdcfg/topic/manual/cwfdcfg_timing.html