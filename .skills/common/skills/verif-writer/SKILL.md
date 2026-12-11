---
name: verif-writer
description: Implement SystemVerilog testbenches and drivers from supplied requirements and an optional testbench plan.
---

# Verification Writer

## Check the inputs

Start only when the user supplies or identifies the testbench requirements and DUT interface. Read any supplied testbench implementation plan. Locate and read the applicable AGENTS.md instructions, the SystemVerilog-format rule, and any required formatting references. If a required input is missing or unreadable, stop and ask for it.

## Write and save the testbench

Implement the requirements and execute any supplied testbench plan. Follow the required testbench architecture and coding conventions exactly:

1. Use a separate testbench file and driver file, with names and locations specified by the user or applicable project instructions.
2. Drive every DUT input exclusively from the driver, excluding any clock and reset inputs. The testbench must not drive DUT inputs other than the clock and resets.
3. Use assertions for every DUT output check. Exercise each specified behavior and check outputs at the required times, including applicable reset, timing, and corner cases.

Derive expected results from the requirements and avoid tasks, functions, and macros where possible. Do not invent behavior. If essential details are missing or the plan conflicts with the requirements, ask for clarification before implementing the affected behavior. If the output names or locations cannot be determined, ask for them.

Only read the RTL to determine the DUT's ports. Do NOT reaad the logic and write testbench logic based off of it. 

## Validate the testbench

Compare both files against the requirements, DUT interface, supplied plan, architecture, and formatting references. Check that the driver is the sole source of every DUT input, that assertions can detect incorrect outputs, and that required scenarios are covered. Correct discrepancies before handoff. Follow project restrictions on compilation and simulation.
