---
name: requirement-extractor
description: Extract and validate requirements for a user-specified topic from a supplied requirements file into a Markdown file in plans/.
---

# Requirement Extractor

## Check the input

Start only when the user supplies or explicitly identifies a readable requirements file. If the file is missing or unreadable, stop before extracting requirements or writing output, and ask for a readable requirements file. Take the topic from the user's request and clarify it if needed.

## Extract and save

Work in the current execution context; do not spawn or delegate to sub-agents. Use the topic and source file path or contents to produce both stages in this order.

1. **Verbatim excerpts.** Copy every relevant detail using the exact source wording. Select the smallest passages that preserve all relevant details and the context needed to interpret them. Put any source locations outside the quoted text.
2. **Summary.** Summarize the completed excerpts. Preserve every relevant detail, including any requirement IDs, obligation levels, conditions, exceptions, dependencies, values, and units. Shorten wording only when each detail and distinction survives. Use only information from the source.

Save the excerpts followed by the summary in one Markdown file under `plans/` at the workspace root. Create the directory if needed. Use the basename the user supplies and append `.md` if needed. If the user gives no name, choose an unused filename that describes the topic. If the source has no matching requirements, record that result in the file.

## Validate the finished file

After saving the file, compare it against the original source and the requested topic. Validate that:

1. The excerpts include all relevant requirements and no unrelated requirements, preserve the source wording exactly, and provide enough surrounding context to interpret each excerpt.
2. The summary is supported only by the source and retains every relevant detail from the excerpts, including IDs, obligation levels, conditions, exceptions, dependencies, values, and units.
3. The output is a single Markdown file in `plans/` at the workspace root, uses the requested basename with a `.md` extension (or an unused descriptive name if none was supplied), and places excerpts before the summary.

Correct any omissions, inaccuracies, unsupported statements, or formatting and naming issues, then repeat the validation against the source. Hand off the saved file only after it passes these checks. If there are no matching requirements, verify that this is clearly recorded in the file.
