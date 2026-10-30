# QTU Requirements Specification

The QTU takes a higher precision input and outputs a lower precision representation of the data.

## Functional Requirements

| ID    | Requirement   |
| ---   | ---           |
| FR-01 | The QTU shall quantize input image and intermediate accumulated data to the correct precision before passing it to the systolic array or writing it to memory. |
| FR-02 | The QTU shall support input precisions of UINT16, 8, and 4 for image data, and INT64, 32, and 16 for intermediate accumlated values. |
| FR-03 | The QTU shall support output precisions of INT16, 8, and 4. |
| FR-04 | The QTU shall be configurable via the control unit to set the input and output precisions. |
| FR-05 | THe QTU shall implement parallel lanes to support the maximum workload required. |

## Resource estimates
The QTU needs a 2-bit configuration register for output precision, a 3-bit configuration register for image data precision, and 10 additional flops for control overhead. Each lane also needs 4 additional flops for control overhead.

Each lane of the QTU also needs a 64-bit multiplier and a 64-bit adder.
