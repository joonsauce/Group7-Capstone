# Activation Unit Requirements Specification

The activation unit implements activation functions. The following are supported:

| Name          | Activation Function   |
| ---           | ---                   |
| ReLU          | `f(x) = max(0, x)`    |
| Leaky ReLU    | `f(x) = max(a*x, x)`, `a` is a positive hparam    |
| SiLU          | `f(x) = x*sigmoid(x)` |

## Functional requirements

| ID    | Requirement   |
| ---   | ---           |
| FR-01 | The activation unit shall have a number of parallel lanes equal to the maximum number of activation operations required at one time. |
| FR-02 | The activation unit shall implement ReLU as an arithmetic comparison. |
| FR-03 | The activation unit shall implement Leaky ReLU as an arithmetic comparison to select between `a*x` and `x`. The multiplication with `a` should be implemented as either quantized multiplication, power-of-2 bit-shift approximation, or a LUT. |
| FR-04 | The activation unit shalle implement SiLU as a LUT based on QTU configuration. |


## Data representation requirements

| ID    | Requirement   |
| ---   | ---           |
| DR-01 | The activation unit shall accommodate all supported precisions (INT4, INT8, INT16). |

## Resource estimates
The activation unit does not need registers.

Each lane requires a 16-bit multiplier.
