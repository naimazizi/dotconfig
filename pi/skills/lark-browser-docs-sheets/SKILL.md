---
name: lark-browser-docs-sheets
description: Read/edit Lark Docs and Sheets.
  Prefer lark-cli; use agent-browser for visual checks, unavailable CLI operations, or simpler small edits.
---

## Choose the tool

Use `lark-cli` first for remote reads and writes, especially bulk or structured changes.
Read the installed `lark-doc` or `lark-sheets` skill and references for the requested operation.
Use `lark-drive` for file search or import and `lark-wiki` to resolve wiki targets.
Check command `--help` rather than guessing flags.

Use `agent-browser` when the CLI is unavailable, lacks the operation or authorization, cannot verify the visual result, or a small edit takes fewer clear UI actions.
Examples include one text replacement, link, heading style, or small border adjustment.
Consider CLI first, but do not force a failed CLI write before choosing a simpler browser edit.
Do not repeat browser actions for bulk edits the CLI can handle.

State why you switch tools.
For authentication or scope errors, consult `lark-shared` and report the blocker.
Do not change authorization without approval or use the browser to bypass permissions or required confirmations.
After a failed or timed-out write, inspect the target before switching or retrying to avoid applying it twice.

## Browser workflow

Only for browser work, read [references/browser.md](references/browser.md) for setup, Docs/Sheets procedures, tested selectors, and limitations.

## Before reporting success

Read changed blocks or cells back through the CLI when available, including formulas and styles where relevant.
For browser edits or visual changes, also verify in the editor.
A tool success response is not verification.
Check unrelated content is unchanged and, for browser writes, Lark shows **Saved to cloud** when available.
After a timeout, inspect before retrying to avoid duplicate writes.
Report the exact changed block or cell range and anything you could not verify.
