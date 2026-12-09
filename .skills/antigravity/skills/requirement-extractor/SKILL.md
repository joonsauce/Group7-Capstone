---
name: requirement-extractor
description: Extract requirements for a user-specified topic from a supplied requirements file into a Markdown file in plans/.
---

# Requirement Extractor

## Check the input

Start only when the user supplies or explicitly identifies a readable requirements file. If the file is missing or unreadable, stop before spawning any sub-agent, extracting requirements, or writing output. Ask for a readable requirements file. Take the topic from the user's request and clarify it if needed.

## Extract and save

Delegate extraction to a fresh Antigravity CLI session using Gemini 4 Hydrogen (High). Run both passes from the workspace root using the authenticated `agy` CLI. Pass each prompt as a single argument and ask the session to perform its assigned pass directly, using read-only access to the supplied files. Use the JSON `response` when `status` is `SUCCESS`.

```text
agy --model gemini-4-hydrogen-high --output-format json --print <prompt>
```

Give the extraction session the topic and the source file path or original contents. Have it return both stages in this order.

1. **Verbatim excerpts.** Copy every relevant detail using the exact source wording. Select the smallest passages that preserve all relevant details and the context needed to interpret them. Put any source locations outside the quoted text.
2. **Summary.** Summarize the completed excerpts. Preserve every relevant detail, including any requirement IDs, obligation levels, conditions, exceptions, dependencies, values, and units. Shorten wording only when each detail and distinction survives. Use only information from the source.

Save the excerpts followed by the summary in one Markdown file under `plans/` at the workspace root. Create the directory if needed. Use the basename the user supplies and append `.md` if needed. If the user gives no name, choose an unused filename that describes the topic. If the source has no matching requirements, record that result in the file.

## Review the finished file

After saving the file, launch a fresh Antigravity CLI session using Gemini 4 Neon (Extra High).

```text
agy --model gemini-4-neon-xhigh --output-format json --print <prompt>
```

Give the reviewer the topic, the original source, the user's filename if provided, and the saved file path. Have it verify that the excerpts cover all and only the relevant details verbatim, the summary retains every detail using only source information, and the file uses the expected `.md` name under `plans/` with the excerpts before the summary.

Resolve any findings and repeat the Gemini 4 Neon (Extra High) review on the revised file. Hand off the saved file after it passes review. If `agy` or either pinned model is unavailable, report the blocker.
