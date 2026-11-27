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
- Layer table for the inference datapath: one record per layer, in execution order. See Layer Compilation.
- Packed weights and biases, in the order the systolic array reads them.
- Memory map, giving the address of every layer's weights, inputs and outputs.
- Reference outputs for each test image: the expected output tensor, candidate boxes and final detections. Used by the testbenches.
- A report listing the model's settings and layers, its total weight size, peak activation memory and MAC operations per frame, and whether it fits the hardware limits.

## Details
- The compiler shall be written in Python.
- The compiler shall be a custom tool that reads the ONNX model directly and targets the team's own RTL. See Selected Approach.
- The compiler shall support every model whose layers the accelerator supports and whose output matches one of the box decoder's decoding modes: anchor-based YOLO (YOLOv3, v4, v5, v7, including tiny versions), anchor-free YOLO (YOLOX, and YOLOv8 and similar), and classification models.
- The compiler shall choose the decoding mode for each model and fill the offset, size and score tables with the functions that model uses.
- SSD models are a stretch goal, because their grid cell sizes are not powers of two.
- The compiler shall reject any model that uses a layer outside the Supported Layers table or exceeds a hardware limit, and shall report the reason, naming the layer.
- The compiler shall quantize the model to INT8 if it is not already quantized.
- The compiler shall remove any box decoding or NMS steps built into the model file, so that these are done by the object detection hardware.
- The compiler shall read the output tensor shape from the model to find the grid sizes and number of classes (for example, an output of 255 × 13 × 13 is a 13 × 13 grid with 3 anchors × 85 values, so 80 classes).
- Class names shall be padded or truncated to 16 characters.
- Running the compiler twice on the same model shall produce identical outputs.

## Supported Layers

The compiler shall accept a model only if every layer in it is in this table.

| Layer | ONNX operators | What the compiler does | Runs on |
| --- | --- | --- | --- |
| Convolution (any kernel size, stride and padding within the hardware limits) | Conv | One layer record, weights packed | Systolic array |
| Depthwise convolution | Conv with groups | One layer record, weights packed | Systolic array, to be confirmed with compute |
| Fully connected | Gemm, MatMul with a constant | Converted to a 1 × 1 convolution | Systolic array |
| Batch normalization | BatchNormalization | Folded into the previous convolution's weights and bias | Nothing, removed |
| Activation: ReLU, Leaky ReLU, SiLU | Relu, LeakyRelu, Sigmoid + Mul | Fused into the previous layer's record | Activation unit |
| Element-wise add | Add | One layer record with two input addresses | To be agreed |
| Max pooling | MaxPool | One layer record | To be agreed |
| Global average pooling | GlobalAveragePool | One layer record | To be agreed |
| Upsample, nearest neighbour, 2 × | Resize | One layer record | To be agreed |
| Concatenate and split along channels | Concat, Split, Slice | No computation: handled by placing data side by side in the memory map | Memory management |
| Output sigmoid, softmax and box decoding | Sigmoid, Softmax and the operators after the output layer | Removed from the model | Box decoder |

- The activation list matches the compute module's activation unit. A model using another activation (for example ReLU6 or hard-swish) shall be rejected until the activation unit supports it.
- Element-wise add, pooling and upsampling are not yet in the compute requirements. Their hardware owner is to be agreed with the compute and control modules.
- Attention and transformer layers (as in YOLOv10, YOLOv11 and RT-DETR) and squeeze-and-excite blocks are not supported.

## Layer Compilation

- The compiler shall walk the model graph and produce an ordered list of layers, each with its type, input and output sizes, kernel size, stride and padding.
- The compiler shall fold each batch normalization layer into the convolution before it.
- The compiler shall fuse each activation into the record of the layer before it.
- The compiler shall end the accelerator's part of the model at the raw output tensors. Everything after them is done by the object detection hardware.
- The compiler shall quantize weights and biases to a precision the compute module supports, and shall calculate each layer's requantization multiplier and shift.
- The compiler shall pack the weights in the order the systolic array reads them. Order to be agreed with the compute module.
- The compiler shall produce one layer record per layer, containing: layer type, input width, height and channels, output channels, kernel size, stride, padding, activation type, requantization multiplier and shift, and the addresses of its input, second input (for add), weights and output. Record format to be agreed with the compute and control modules.
- The compiler shall assign every layer's weights, inputs and outputs an address, with no overlaps, and shall split any layer that does not fit the on-chip buffers. Buffer sizes and addressing to be agreed with the memory management module.
- The compiler shall include a simulator that runs the model from the layer table and packed weights using integer arithmetic only, as the hardware does. Its outputs shall match the original quantized model within 1 least significant bit, and shall be used as the reference outputs.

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

## Selected Approach

**Custom ONNX compiler [1], [2].** The hardware stays fixed and the compiler turns each model into a configuration image that is loaded at startup.

- It targets the team's own RTL directly.
- Switching models needs no re-synthesis, only a different configuration image.
- It follows the design flow of Angel-Eye [1] and uses the integer-only quantization scheme of Jacob et al. [2].
- The cost is development effort, since the team writes the compiler itself.

## Implementation

The compiler is a Python command-line tool. It runs these steps in order, and stops with an error message if any step fails.

1. **Import.** Load the ONNX file and detect the model family (anchor-based YOLO, anchor-free YOLO or classification) from the shape of its output tensors.
2. **Layer extraction.** Walk the graph and build the ordered layer list, with each layer's type, sizes, kernel, stride and padding.
3. **Lowering.** Fold batch normalization into the convolutions, fuse activations into the layer before them, convert fully connected layers to 1 × 1 convolutions, and cut the graph at the raw output tensors. Any layer left over that is not in the Supported Layers table is an error.
4. **Quantization and packing.** Quantize weights and biases, calculate each layer's requantization multiplier and shift, and pack the weights in the order the systolic array reads them.
5. **Memory map.** Give every layer's weights, inputs and outputs an address, and split layers that do not fit the on-chip buffers.
6. **Lookup tables.** Generate the offset, size and score tables for each output from that output's quantization scale and zero point, with dequantization folded in.
7. **Output.** Write the configuration image, layer table, packed weights, lookup tables and class names as memory initialization files, plus a readable dump of all settings and the report.
8. **Validation.** Run the test images through the integer-only simulator, compare against the original quantized model, and save the results as reference outputs.

- The compiler shall be developed and tested with one model of each type: a classifier (for example MobileNet), YOLOv5n and YOLOv8n.
- The first step of the work is the configuration format (what each address and record holds), since the hardware modules and the compiler are both built against it.

## References

[1] K. Guo et al., "Angel-Eye: A complete design flow for mapping CNN onto embedded FPGA," *IEEE Trans. Comput.-Aided Design Integr. Circuits Syst.*, vol. 37, no. 1, pp. 35–47, Jan. 2018.

[2] B. Jacob et al., "Quantization and training of neural networks for efficient integer-arithmetic-only inference," in *Proc. IEEE Conf. Comput. Vis. Pattern Recognit. (CVPR)*, 2018, pp. 2704–2713.
