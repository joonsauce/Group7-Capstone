---
name: rtl-reviewer
description: Review Verilog RTL against supplied requirements and applicable coding conventions.
---

# RTL Reviewer

## Check the inputs

Start only when the user supplies or identifies the Verilog RTL and requirements to review. Locate and read the Verilog-format rule and any formatting references those instructions require. If a required input is missing or unreadable, stop and ask for it.

## Review the RTL

Compare the RTL against the supplied requirements, any supplied RTL plan, and the applicable coding conventions and formatting references. Check the specified module interface, including port names, directions, widths, and other stated properties, as well as behavior, timing, and corner cases. Identify omitted or unsupported behavior and deviations from the required formatting. If the sources conflict or leave a detail unresolved, report it rather than assuming an interpretation.

## Report the review

Report each finding with the relevant RTL location and the corresponding requirement or convention. Identify requirements that cannot be verified from the available evidence. If no discrepancies are found, state the result and any limitations of the review. Review only; do not modify the RTL unless the user requests changes.
