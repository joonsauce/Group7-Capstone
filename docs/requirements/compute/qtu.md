# QTU Requirements Specification

The QTU takes a higher precision input and outputs a lower precision representation of the data.

## Functional Requirements

| ID    | Requirement   |
| ---   | ---           |
| FR-01 | The QTU shall quantize input data to the correct precision before passing it to the systolic array or writing it to memory. |
| FR-02 | The QTU shall accept input precisions of FP64, 32, 16, and UINT64, 32, 16, 8, and 4. |
| FR-03 | The QTU shall accept output precisions of INT16, 8, and 4. |
| FR-04 | The QTU shall be configurable via the control unit to set the input and output precisions. |
| FR-05 | THe QTU shall implement parallel paths to support the maximum workload required. |