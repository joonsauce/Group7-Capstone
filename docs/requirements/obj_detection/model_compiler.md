# Model Compiler Requirements

The model compiler is a software tool that runs once on a PC, before the model is loaded onto the FPGA. It reads a trained model and produces a configuration image: every model-specific setting the hardware needs. At startup, the configuration loader reads this image from memory and writes it into the hardware, so switching models only means loading a different image, with no re-synthesis. It does not run on the FPGA, so it is not subject to the HDL-only rule, which applies to the inference path on the chip.

## Inputs
- Trained model file, in ONNX format.
- Model configuration file, giving the anchor sizes.
- Label file, giving the class names.
- Hardware limits file, giving the maximum sizes the hardware supports.
- Test images, used to generate reference outputs.

## Outputs
- Configuration image for the object detection module: a list of (address, value) pairs following the configuration map below, containing
  - detection settings: model input size, number of grids, grid sizes, strides, anchors per cell, anchor sizes, number of classes and screen scaling factors
  - the decoding mode and the offset, size and score lookup tables, generated from the model's functions and its output layer's quantization scale and zero point
  - class names, generated from the label file
- Weights and layer settings for the inference datapath. Format to be agreed with the digital logic optimization and memory management modules.
- Reference outputs for each test image: the expected output tensor, candidate boxes and final detections. Used by the testbenches.
- A report listing the model's settings and whether it fits the hardware limits.

## Details
- The compiler shall be written in Python.
- The compiler shall support every model whose layers the accelerator supports and whose output matches one of the box decoder's decoding modes: anchor-based YOLO (YOLOv3, v4, v5, v7, including tiny versions), anchor-free YOLO (YOLOX, and YOLOv8 and similar), and classification models.
- The compiler shall choose the decoding mode for each model and fill the offset, size and score tables with the functions that model uses.
- SSD models are a stretch goal, because their grid cell sizes are not powers of two.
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
| Predictions (anchors) per grid cell | 3 |
| Values per prediction | 255 |
| Distribution bins per box edge | 16 |
| Number of classes | 128 |
| Grid stride | power of two, 8 to 64 |
| Output value format | signed INT8 |

## Configuration Map (object detection module)

Each address holds one 16-bit value. Unused bits are 0.

| Address (hex) | Setting | Used by |
| --- | --- | --- |
| 000 | Model input width, in pixels | Box decoder |
| 001 | Model input height, in pixels | Box decoder |
| 002 | Number of grids (1 to 3) | Box decoder |
| 003 | Predictions per grid cell (1 to 3) | Box decoder |
| 004 | Number of classes (1 to 128) | Box decoder |
| 005 | Box size mode: 0 = size table × anchor, 1 = size table × stride, 2 = distribution | Box decoder |
| 006 | Confidence mode: 0 = objectness × class, 1 = class only, 2 = softmax over classes | Box decoder |
| 007 | Output mode: 0 = boxes, 1 = whole-frame classification | Box decoder |
| 008 + 4g | Grid g width, in cells (g = 0, 1, 2) | Box decoder |
| 009 + 4g | Grid g height, in cells | Box decoder |
| 00A + 4g | Grid g stride, as log2 (3 to 6) | Box decoder |
| 014 | Values per prediction (up to 255) | Box decoder |
| 015 | Distribution bins per box edge (up to 16) | Box decoder |
| 020 + 2a | Anchor a width, in pixels (a = 0 to 8) | Box decoder |
| 021 + 2a | Anchor a height, in pixels | Box decoder |
| 040 | Horizontal scale factor, model to screen (unsigned, 4 integer and 8 fraction bits) | NMS unit |
| 041 | Vertical scale factor, model to screen (same format) | NMS unit |
| 042 | Letterbox mode: rows of padding at the top of the model input. Crop mode: rows cut off the top of the screen | NMS unit |
| 043 | Screen width, in pixels | NMS unit |
| 044 | Screen height, in pixels | NMS unit |
| 045 | Fit mode: 0 = letterbox, 1 = crop | NMS unit |
| 100 to 1FF | Score table, 256 entries (usually sigmoid) | Box decoder |
| 200 to 2FF | Size table, 256 entries (usually exponential) | Box decoder |
| 300 to 3FF | Offset table, 256 entries (sigmoid, scaled sigmoid or plain value) | Box decoder |
| 800 to FFF | Class names: address 800 + 16 × class + character, one ASCII character per entry | Overlay renderer |

## Stages
1. One model end to end, with all settings loaded at startup from its configuration image.
2. Several models in the supported family, each checked against the hardware limits, switched by loading a different configuration image.

## Supported Decoding Modes

| Decoding mode | Box position | Box size | Confidence | Example models |
| --- | --- | --- | --- | --- |
| Anchor-based YOLO | (cell + offset table) × stride | size table × anchor | objectness × class | YOLOv3, v4, v5, v7 |
| Anchor-free YOLO, direct | (cell + offset table) × stride | size table × stride | objectness × class | YOLOX |
| Anchor-free YOLO, distribution | cell centre ± edge distances × stride | each edge: softmax over bins, then weighted sum | class only | YOLOv8 and similar |
| Classification | whole frame | whole frame | softmax over classes | MobileNet, ResNet |

Differences that only change a nonlinear function (for example, YOLOv5's (2 × sigmoid)² box sizes, or YOLOX's unscaled offsets) are handled by loading different table contents, with no extra hardware.
