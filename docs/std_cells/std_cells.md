# Standard cells

Placeholder standard cell library in `rtl/std_cells/`, used until a PDK is chosen. In Phase 4 each cell can be
replaced by (or aliased to) the PDK equivalent - pin names are kept scalar (`A0`, `S0`, ...) to make that mapping 1:1.

All cells have a single output `Y` and a `PROP_DELAY` parameter (ns, applied per basic cell when `SIM_DELAY` is defined).
Combined cells are purely structural, so their delay is the sum of the basic cells on the path.

## Basic cells

| cell | pins | function |
|------|------|----------|
| `and2` | `Y, A, B` | `A & B` |
| `or2` | `Y, A, B` | `A \| B` |
| `inv` | `Y, A` | `~A` |
| `buf1` | `Y, A` | `A` |
| `xor2` | `Y, A, B` | `A ^ B` |
| `nand2` | `Y, A, B` | `~(A & B)` |
| `mux2` | `Y, A0, A1, S` | `S ? A1 : A0` |
| `nor2` | `Y, A, B` | `~(A \| B)` |
| `xnor2` | `Y, A, B` | `~(A ^ B)` |

The buffer is named `buf1` because `buf` is a reserved Verilog keyword (built-in gate primitive).

## Combined cells

| cell | pins | function | built from |
|------|------|----------|------------|
| `and3` | `Y, A, B, C` | `A & B & C` | 2x `and2` |
| `and4` | `Y, A, B, C, D` | `A & B & C & D` | 3x `and2` (balanced tree) |
| `or3` | `Y, A, B, C` | `A \| B \| C` | 2x `or2` |
| `or4` | `Y, A, B, C, D` | `A \| B \| C \| D` | 3x `or2` (balanced tree) |
| `nand3` | `Y, A, B, C` | `~(A & B & C)` | `and2` + `nand2` |
| `nor3` | `Y, A, B, C` | `~(A \| B \| C)` | `or3` + `inv` |
| `xor3` | `Y, A, B, C` | `A ^ B ^ C` | 2x `xor2` |
| `mux4` | `Y, A0..A3, S0, S1` | `Y = A[{S1,S0}]` | 3x `mux2` |
| `mux8` | `Y, A0..A7, S0, S1, S2` | `Y = A[{S2,S1,S0}]` | 2x `mux4` + `mux2` |

For muxes `S0` is the select LSB.

## Simulating

Each cell has `tb/block_level/std_cells/tb_<cell>.sv`, a driver, a `.f` file and a `sim_<cell>.sh` script
(see [tb_instructions](/docs/tb/tb_instructions.md)). To run all of them:

```bash
bash scripts/block_level/std_cells/sim_all.sh
```

The testbenches use random stimulus from each cell's driver (`ITERATION_COUNT` iterations).
The new ones also print how many of the cell's input combinations the random run hit, e.g.
`tb_mux8: 32768 random iterations, 2048/2048 input combinations covered`.
