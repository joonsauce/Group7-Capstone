---
name: verif-reviewer
description: Review and correct SystemVerilog testbenches and drivers against supplied requirements and the required testbench architecture.
---

# Verification Reviewer

## Check the inputs

Start only when the user supplies or identifies the testbench, driver, requirements, and DUT interface to review. Read any supplied testbench plan. Locate and read the applicable AGENTS.md instructions, the SystemVerilog-format rule, and any required formatting references. If a required input is missing or unreadable, stop and ask for it.

## Review and correct the testbench

Compare both files against the requirements, DUT interface, supplied plan, architecture, and coding conventions. Verify that:

1. The testbench and driver are separate files with the required names and locations, and the driver exclusively drives every DUT input, excluding any clock and reset inputs.
2. Every DUT output check uses an assertion, and the checks can detect incorrect outputs at the required times. Required behaviors, including applicable reset, timing, and corner cases, have appropriate stimulus and checks.
3. Expected results are supported by the requirements and the files follow the required formatting and coding conventions.

Correct discrepancies supported by the supplied evidence within the testbench and driver, unless the user requests a review without edits. Do not modify the DUT to make the testbench pass. If sources conflict or leave behavior unresolved, report it and seek clarification before changing the affected checks.

## Report the review

Report changes made and any remaining findings with the relevant file locations and corresponding requirements or conventions. Identify requirements that cannot be verified from the available evidence. If no discrepancies are found, state the result and any limitations. Follow project restrictions on compilation and simulation.
