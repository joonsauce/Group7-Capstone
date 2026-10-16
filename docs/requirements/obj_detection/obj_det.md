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
* The module must use at most x flip-flops, x LUTs, x DSP slices and x block RAMs.

## Box Decoder

* There shall be 1 box decoder.
* The box decoder must accept the output tensor from the inference unit as an input.
* The box decoder must convert the tensor into boxes, confidence scores and class labels.
* The box decoder must discard boxes below a confidence threshold.
* Sigmoid and exponential functions shall be implemented as lookup tables.
* The box decoder must process one tensor value per clock cycle.

[Box Decoder Requirements](obj_det/box_decode.md)

## NMS Unit

* There shall be 1 NMS unit.
* The NMS unit must keep at most x of the highest-scoring boxes.
* The NMS unit must remove boxes that overlap a higher-scoring box of the same class by more than an IoU threshold.
* The NMS unit must scale the kept boxes from model coordinates to screen coordinates.
* The NMS unit must finish within x clock cycles.

[NMS Unit Requirements](obj_det/nms_unit.md)

## Overlay Renderer

* There shall be 1 overlay renderer.
* The overlay renderer must take the video stream as an input.
* The overlay renderer must draw a box and a label for each detection on every frame.
* The overlay renderer must work on the video stream directly, with no frame buffer.
* The overlay renderer must only switch to new detections between frames.
* The overlay renderer must delay the video by a fixed x clock cycles.

[Overlay Renderer Requirements](obj_det/ovl_render.md)