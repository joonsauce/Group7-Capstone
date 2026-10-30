# Compute Optimization Requirements Specification
This document describes the requirements for the compute block of the circuit.

## Key Terms
| Name  | Definition            |
| ---   | ---                   |
| MAC   | multiply-accumulate   |
| QTU   | quantization unit     |
| ReLU  | rectified linear unit |
| PE    | processing element    |
| WS    | weight-stationary     |
| SA    | systolic array        |
| ACTU  | activation unit       |

## Parameters
| Name          | Description   |
| ---           | ---           |
| `sa_cores`    | number of systolic array cores    |
| `sa_size`     | height and width of each SA       |
| `qtu_lanes`   | number of lanes in the QTU    |
| `actu_lanes`  | number of lanes in the ACTU   |

## Quantization Unit
[QTU Requirements Specifications](./qtu.md)

## Systolic Array
[Systolic Array Requirements Specifications](./systolic_array.md)

## Activation Unit
[Activation Unit Requirements Specifications](./activation_unit.md)

## Interfacing with Object Detection
The format of the output data is dynamic and is determined by the model and compiler. The output data will be passed to the Object Detection module to be decoded and processed.

## Resource Estimates
| Block     | Flops                     | 64-bit Adders         | 16-bit Multipliers    | 64-bit Multipliers    |
| ---       | ---                       | ---                   | ---                   | ---                   |
| SA        | `128*sa_cores*sa_size**2` | `sa_cores*sa_size**2` | `sa_cores*sa_size**2` | None                  |
| QTU       | `15 + 4*qtu_lanes`        | `qtu_lanes`           | None                  | `qtu_lanes`           |
| ACTU      | None                      | None                  | `actu_lanes`          | None                  |
