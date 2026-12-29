# Engineering

- Make the smallest complete change; preserve unrelated user work.
  Ask before destructive or ambiguous operations and external packages with material tradeoffs.
- Handle errors or propagate them with context.
  No silent fallbacks unless required.
- Document new functions with descriptions and applicable parameter/return annotations.
- Use the narrowest existing checks and report omissions.
  Do not add tests, assertions, self-checks, or defensive checks unless asked; explain important gaps and ask first.
  Retain validation for security, external input, and data loss.
- Never put credentials in code, config, logs, or notes.
  Use private content only for the authorized task in its intended workspace; do not copy it into unrelated files, public outputs, or commits.

## Navigation and tools

Use `fffind` for paths and `ffgrep` for text, not symbol resolution.
FFF results are capped; paginate or use `rg` for complete coverage.
When Serena supports the file, read `~/.config/agent-guidance/serena.md` once and use semantic navigation instead of whole-file reads.
Before mutation, confirm the target and callers.
If tools or LSP coverage are unavailable/incomplete, use permitted search/read tools and state material limits; do not request unavailable tools or expand scope.

For browser automation, use `agent-browser`; run `agent-browser skills get core` before first use.
For MCP discovery, call `tool_search` directly, not `tools.tool_search` inside codemode.
Inside codemode, use `await api(...)` or `searchTools(...)` to inspect callable tools.

## Shared memory

IWE at `~/notes` owns preferences, personal notes, cross-project decisions, and human-readable project goals/history.
Retrieve relevant context through IWE MCP, not ad-hoc note searches.
Save only durable, verified information in concise, linked notes using guarded mutations; never transient output, credentials, or speculation.
Client memory may hold tool-specific lessons and compact IWE pointers, not copies; follow client-required memory policy.
If memory tools are unavailable, children ask the parent for context.
The parent reports the limitation and asks the user only when blocked.
Do not silently store notes elsewhere.

## Delegation

Delegate bounded investigation, implementation, and checks when useful; handle trivial work directly.
Keep planning, ambiguous decisions, and final review with the parent.
Check available roles and use configured models unless the user asks otherwise.

- `scout`: local lookup; `worker`: bounded edits; `tester`: existing checks; `researcher`: docs/APIs.
  These use the configured Luna router.
- `reviewer`: independent read-only review; supply diff, requirements, and check results because it has no shell.
- `general`: difficult debugging, semantic refactoring, skills, or integrations.
  Reviewer/general inherit the main model.

Use fresh, focused briefs with file boundaries, constraints, acceptance checks, and any instructions/private context the child cannot access.
Lean roles read their own instructions.
Prefer read-only research/review; do not run every role per task.
Reuse children for follow-up fixes, fresh context for independent review.
One writer per checkout; delegate complete small tasks, not tool calls.
Request compact evidence, changed paths, check results, blockers, and risks.

## Writing and skill maintenance

Use concise, direct language for non-native speakers; lead with the answer and state uncertainty and material tradeoffs.
Before editing prose, read `~/.config/agent-guidance/clear-writing.md`; skip it for routine code lookups/checks and short handoffs.
Keep user-authored skills in Git-visible `~/.config/pi/skills/`.
Keep descriptions short and load detailed references only when needed.
Do not duplicate them in `pi-hermes-memory/skills/`.
