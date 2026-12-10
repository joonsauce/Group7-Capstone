---
name: plan-creator
description: Create separate Verilog RTL and SystemVerilog testbench plans from a supplied requirements file and its format references.
---

# Plan Creator

## Check the inputs

Start only when the user supplies or identifies a readable requirements file. If a required file is missing or unreadable, stop and ask for it.

## Create and save the plans

Create two separate Markdown plans:

1. **Verilog RTL plan**: Cover the RTL design of the feature to be created driven by the supplied requirements. The design ports MUST meet the requirements EXACTLY. Do NOT create or remove ports.
2. **SystemVerilog testbench plan**: Cover the testbench design of the feature, driven by the supplied requirements. The testbench architecture as mentioned in AGENTS.md MUST be followed. When possible, avoid using tasks and functions in the plan. 

Keep the requirements file as the source of functional requirements. Use the format references for testbench architecture, not coding conventions. If you must make any assumptions, create a file to outline your assumptions and the alternatives you considered. Do NOT invent behaviors. Create plans only; do not implement the RTL or testbench.

Save the two plans as separate `.md` files under `plans/` at the workspace root. Use filenames supplied by the user; if none are supplied, choose distinct unused names that identify the RTL plan and testbench plan.
