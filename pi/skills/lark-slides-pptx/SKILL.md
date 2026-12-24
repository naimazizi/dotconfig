---
name: lark-slides-pptx
description: Create/edit Lark Slides or local PPTX.
  Prefer native lark-cli for Lark, agent-browser for simpler UI edits, and python-pptx for local files.
---

# Lark Slides and local PPTX

## Choose the tool

For remote Lark Slides work, start with `lark-cli` and use the lean workflow below for Pi slide tasks.
Read only relevant installed CLI references; do not adopt unrelated design quotas or read every reference.
Do not modify installed skills under `~/.agents`.
Use `lark-drive` for PPTX import and check command `--help` rather than guessing flags.
Prefer targeted edits to the existing deck over export and reimport.

Use `agent-browser` when CLI support or authorization is unavailable, visual inspection is needed, or a small UI edit is simpler.
For example, one title or text-box adjustment may take less effort than building a CLI payload.
Consider CLI first, but do not force a failed write before choosing a simpler browser edit.
State why you switch.
For authentication or scope errors, consult `lark-shared` and report the blocker.
Do not change authorization or bypass resource permissions or required confirmations.

Before browser work, read the `agent-browser` skill and run `agent-browser skills get core`.
Use the existing signed-in browser with `agent-browser --auto-connect tab`, asking approval when prompted.
Confirm the deck, slide, and selected element before editing.
Use fresh snapshots or screenshots and visible controls, not private endpoints or credentials.
Keep private screenshots and logs out of Git.
Read back remote changes with the CLI when available and inspect visual changes in the editor.
For browser writes, check **Saved to cloud** when available.
After a failed or timed-out write, inspect the target before retrying or switching tools.
Report anything unverified.

When the user requests a local PPTX or agrees to local fallback, use `python-pptx` to create a file for manual import.
This path needs no PowerPoint license or Lark authentication.
Keep local-only requests local unless remote work is requested.

## Lean native Slides workflow

1. Confirm the deliverable and scope.
   For a new deck, make a concise outline with one main point per slide and reuse the user's style or template.
   Match content density to the audience.
   Do not require fixed counts of images, cards, or words; invent no data or filler to meet a quota.
   A separate planning JSON is optional for a large deck, not required for a small task.
2. Discover commands with `lark-cli slides --help`, then read only the chosen command's help and reference.
   References are under `~/.agents/skills/lark-slides/references/` and available as `lark-cli skills read lark-slides/references/<path>`.
   Read `lark-shared` for identity, authorization, and confirmation rules.
   Use `--as user` unless bot-owned work is requested.
3. Before generating XML, read `xml/xml-schema-quick-ref.md`.
   Consult `xml/slides_xml_schema_definition.xml` only for unresolved syntax.
   Read chart, table, image, or template references only as needed.
   Technical constraints and permission checks still apply; this workflow replaces upstream design quotas and mandatory planning overhead.
4. Keep payloads and assets outside Git, for example `~/Downloads/Lark-Slides/<deck-name>/`, and run CLI commands there because file arguments must be relative to the working directory.
   Save one complete `<slide>` XML per page, not large XML strings in shell commands.
   Reuse layouts; do not build a generator framework for a small deck.
5. Create decks with `+create` and repeated `--slide @page.xml` for up to 10 pages.
   For larger decks, create once and use `+add-slide` per page.
   For revisions, read the target page and prefer `+replace-slide` for individual blocks.
   Use `+update-slide` only for an intended whole-page rewrite because omitted elements are deleted.
   Preserve deck and slide IDs, unrelated content, and page order.
6. Validate full-slide XML with installed `scripts/xml_lint.py`, following the chosen command reference.
   Fix structural errors and inspect layout warnings; do not add content just to increase density.
   After writing, use `+xml-get` for affected pages or the whole new deck.
   Save large readbacks and inspect relevant sections.
   Use `+screenshot` and inspect new or visually changed pages for clipping, missing assets, alignment, and readability.
   Static XML checks do not prove visual correctness.
7. Record returned deck and slide IDs.
   Report the link, changes, and verification limits.
   Creation is not atomic.
   If it partly fails, inspect the deck and resume only missing work; do not create a duplicate.

Use native charts or tables when requested and supported, rather than importing approximations.
Native Slides avoids PPTX import conversion but still needs visual verification.
Token savings depend on reuse, payload size, and repair work; do not claim measured savings without a benchmark.

## Local PPTX

For a requested local PPTX or approved fallback, read [references/local-pptx.md](references/local-pptx.md) before building.
It contains environment setup, Lark import restrictions, layout patterns, and delivery checks.
Do not load it for native Slides tasks.
