# Object Detection Module High-level Requirements

## Key Terms

* Tensor: the raw output values of the neural network for one image
* NMS: Non-maximum suppression, removing duplicate boxes that cover the same object
* IoU: Intersection over union, how much two boxes overlap
* Candidate: a decoded box before NMS
* Detection: a box that survived NMS

## Overview

The module turns the model's output tensor into labelled boxes and draws them onto the outgoing video.

tensor → Box Decoder → NMS Unit → Overlay Renderer → video out

## Module-wide

* When the reset is asserted, all internal flops must reset to 0.
* When the reset is asserted, all outputs must be 0.
* All logic shall be written in HDL, with no soft processor and no floating point.
* The module must use at most 4,000 flip-flops, 6,000 LUTs, 10 DSP slices and 6 BRAM18. See [Design Rationale](rationale.md) for the calculations.
* All model-specific settings (grid sizes, anchors, number of classes, lookup tables and class names) shall come from the model compiler, not be written into the HDL by hand.

## Box Decoder

* There shall be 1 box decoder.
* The box decoder must accept the output tensor from the inference unit as an input.
* The box decoder must convert the tensor into boxes, confidence scores and class labels.
* The box decoder must discard boxes below a confidence threshold.
* Sigmoid and exponential functions shall be implemented as lookup tables.
* The box decoder must process one tensor value per clock cycle.

[Box Decoder Requirements](box_decode.md)

## NMS Unit

* There shall be 1 NMS unit.
* The NMS unit must keep at most 16 of the highest-scoring boxes.
* The NMS unit must remove boxes that overlap a higher-scoring box of the same class by more than an IoU threshold.
* The NMS unit must scale the kept boxes from model coordinates to screen coordinates.
* The NMS unit must finish within 300 clock cycles after the last candidate.

[NMS Unit Requirements](nms_unit.md)

## Overlay Renderer

* There shall be 1 overlay renderer.
* The overlay renderer must take the video stream as an input.
* The overlay renderer must draw a box and a label for each detection on every frame.
* The overlay renderer must work on the video stream directly, with no frame buffer.
* The overlay renderer must only switch to new detections between frames.
* The overlay renderer must delay the video by a fixed 4 clock cycles.

[Overlay Renderer Requirements](ovl_render.md)

## Model Compiler

* There shall be 1 model compiler, run on a PC before the model is loaded.
* The model compiler must read a trained model file and produce the settings and data files the object detection hardware needs.
* The model compiler must check that a model fits the hardware limits, and reject it with a reason if it does not.
* The model compiler must support anchor-based YOLO models (YOLOv3, v4, v5 and v7 layouts).
* The model compiler must produce reference outputs for test images, for use in testbenches.

[Model Compiler Requirements](model_compiler.md)
