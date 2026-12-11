---
name: rtl-writer
description: Implement Verilog RTL from supplied requirements and an optional implementation plan, following applicable coding conventions.
---

# RTL Writer

## Check the inputs

Start only when the user supplies or identifies the RTL requirements. Read any RTL implementation plan supplied for the task. Locate and read the Verilog-format rule and any formatting references those instructions require. If a required input is missing or unreadable, stop and ask for it.

## Write and save the RTL

Implement the requested Verilog RTL from the requirements and execute the supplied RTL plan, if any. Follow the applicable coding conventions and reference formatting exactly. Match the specified module interface, including port names, directions, widths, and other stated properties; do not add or remove ports or invent behavior. If the plan conflicts with the requirements, or essential details are missing, ask for clarification before implementing the affected behavior.

Save the RTL to the location and with the filename specified by the user or applicable project instructions. If these cannot be determined, ask for them.

## Validate the RTL

Compare the written RTL with the requirements, any supplied plan, and the applicable coding conventions and references. Check the specified interface, behavior, timing, and corner cases; correct discrepancies before handing it off. Follow project restrictions on compilation and simulation.
