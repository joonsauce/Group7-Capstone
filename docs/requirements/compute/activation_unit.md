# Activation Unit Requirements Specification

The activation unit implements an activation function. The only activation function supported is ReLU:

    f(x) = max(0, x)

## Functional requirements

| ID    | Requirement   |
| ---   | ---           |
| FR-01 | The activation unit shall implement the ReLU activation function. |
| FR-02 | The activation unit shall have a number of parallel paths equal to the maximum number of activation operations required at one time. |

## Data representation requirements

| ID    | Requirement   |
| ---   | ---           |
| DR-01 | The activation unit shall accommodate all supported precisions (INT4, INT8, INT16). |