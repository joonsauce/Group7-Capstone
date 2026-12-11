# AGENTS.md

## Environment
- Use a Unix environment (WSL on Windows, terminal on Mac).
- Use Icarus Verilog 13.0 with `-g2012` for SystemVerilog.

## Layout
- All documentation lives in $REPO_ROOT/docs
- Under `$REPO_ROOT`, keep all Verilog RTL in `rtl/`, all SystemVerilog testbenches in `tb/`, and testbench drivers in `tb/drivers/`.

## Testbench Architecture
- Each testbench uses two files, `tb_<feature>.sv` (testbench) and `<feature>_driver.sv` (driver).
- The testbench 
- Drive all DUT inputs exclusively from the driver, excluding clock and reset.
- The testbench must be a module and the driver must be a class.
- Use assertions for every DUT output check.

## Code Style
- Use four spaces per indent.
- Use short comments only when essential.
- Avoid functions, tasks, and macros where possible.
- Replace arithmetic with logic gates where possible.

## Agent Rules
- No git commands
- Never attempt to compile or run simulations.
- Match reference file formatting exactly unless explicitly told otherwise, even if another format seems better.
