# AGENTS.md

## Environment Requirements
- Must be a Unix environment. Windows: use WSL; Mac: use terminal
- Compiler used is Icarus Verilog 13.0 with `-g2012` flag for SystemVerilog support

## Folder Structure
- All documentation lives in $REPO_ROOT/docs
- All Verilog RTL lives in $REPO_ROOT/rtl
- All SystemVerilog Testbench files live in $REPO_ROOT/tb
- Testbench drivers are found in $REPO_ROOT/tb/drivers

## Testbench Architecture
- Each testbench is run with two files - tb_<feature>.sv (testbench) and <feature>_driver.sv (driver). 
- Inputs to the DUT must be driven by the driver. The testbench must not change input values of the DUT
- When checking the outputs of the DUT, assertions are mandatory.

## Code Style
- Indents must be four spaces, not tab characters
- Keep comments short and only when it is absolutely necessary
- Avoid uses of functions, tasks, and macros whenever possible
- Avoid performing arithmetics whenever possible and use logic gates instead

## Agent Behaviors
- No git commands
- Do NOT attempt to compile or run the simulations
- Follow reference file formatting EXACTLY unless explicitly stated otherwise, even if there is a "better" method