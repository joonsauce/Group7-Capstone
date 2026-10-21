# Model Compiler Requirements

The model compiler is a software tool that runs once on a PC, before the model is loaded onto the FPGA. It reads a trained model and produces the settings and data files the hardware needs. It does not run on the FPGA, so it is not subject to the HDL-only rule, which applies to the inference path on the chip.

## Inputs
- Trained model file, in ONNX format.
- Model configuration file, giving the anchor sizes.
- Label file, giving the class names.
- Hardware limits file, giving the maximum sizes the hardware supports.
- Test images, used to generate reference outputs.

## Outputs
- Detection settings: model input size, number of grids, grid sizes, strides, anchors per cell, anchor sizes and number of classes. Written as an HDL parameter file.
- Sigmoid and exponential lookup table contents, generated from the output layer's quantization scale and zero point. Written as .mem files for the box decoder.
- Class-name ROM contents, generated from the label file. Written as a .mem file for the overlay renderer.
- Weights and layer settings for the inference datapath. Format to be agreed with the digital logic optimization and memory management modules.
- Reference outputs for each test image: the expected output tensor, candidate boxes and final detections. Used by the testbenches.
- A report listing the model's settings and whether it fits the hardware limits.

## Details
- The compiler shall be written in Python.
- The compiler shall support anchor-based YOLO models (YOLOv3, YOLOv4, YOLOv5 and YOLOv7 layouts, including their tiny versions).
- The compiler shall reject any model that uses an unsupported layer or exceeds a hardware limit, and shall report the reason.
- The compiler shall quantize the model to INT8 if it is not already quantized.
- The compiler shall remove any box decoding or NMS steps built into the model file, so that these are done by the object detection hardware.
- The compiler shall read the output tensor shape from the model to find the grid sizes and number of classes (for example, an output of 255 × 13 × 13 is a 13 × 13 grid with 3 anchors × 85 values, so 80 classes).
- Class names shall be padded or truncated to 16 characters.
- Running the compiler twice on the same model shall produce identical outputs.

## Hardware Limits (object detection module)

| Setting | Maximum |
| --- | --- |
| Model input size | 1024 × 1024 |
| Number of grids (detection heads) | 3 |
| Anchors per grid cell | 3 |
| Number of classes | 128 |
| Grid stride | power of two, 8 to 64 |
| Output value format | signed INT8 |

## Stages
1. One model end to end. Settings are built in at synthesis using the parameter file and .mem files, so switching models means re-running synthesis.
2. Several models in the supported family, each checked against the hardware limits.
3. Stretch goal: settings loaded at startup by an on-chip configuration loader, so models can be switched without re-running synthesis.
