# Engineering approach

- Do not add silent fallback behavior unless requirements need it.
  Surface actionable errors.
- Never swallow errors; handle them or propagate them with context.
- Ask before adding external packages when tradeoffs matter.
- Do not revert, overwrite, or reformat unrelated user changes.
- Document functions you write with a description and parameter and return annotations where applicable, using the language's conventions.
- Validate changed behavior with the narrowest relevant check; report checks not run.
- Do not add tests, assertions, self-checks, or defensive checks unless asked.
  Use existing tests or targeted syntax checks when appropriate.
  If a new test is important, explain the risk and ask first.
  Keep validation needed for security, external input, or data loss.
- Never put secrets, tokens, or credentials in code, config, logs, or notes.
- Use private content only for the authorized task and its intended private documents or workspace.
  Do not disclose it or copy it into unrelated files, public outputs, or commits.
- Ask before destructive or ambiguous operations; do not guess scope.
- Write clear language for non-native speakers.

## Code navigation

When available to this agent, use `fffind` to discover files and `ffgrep` to search text patterns, not to resolve symbols.
For a complete text search, follow `ffgrep` pagination or use `rg`; `ffgrep` results are ranked and capped.
When Serena is available and supports the file, read `~/.config/agent-guidance/serena.md` before using it.
Use semantic navigation instead of reading whole code files.
Read only the symbol bodies needed for the task.

Before a mutation, confirm the target file and symbol, check relevant callers, and preserve unrelated changes.
Tool availability is not permission to edit outside the task.
If these tools or LSP support are unavailable, or results are incomplete, use the search and read tools permitted for this agent.
State the limitation when it matters.
Do not request unavailable tools when permitted tools can answer the question.

## Browser automation

Use `agent-browser` for browser automation.
Before the first use, run `agent-browser skills get core` and follow it.

## Shared memory

IWE workspace: `~/notes`.
It is shared human-and-agent memory; use IWE MCP tools, not ad-hoc note searches.

- IWE owns user preferences, personal notes, cross-project decisions, and human-readable project goals, history, and milestones.
  Retrieve relevant context before work that depends on it.
- Serena owns repository implementation details: architecture, code conventions, and recurring development commands.
  Store these in Serena rather than repeating them in IWE.
- Client-native memory, including Pi memory, may hold tool-specific lessons and compact pointers to IWE or Serena entries.
  Avoid copying their full content.
  Follow any client-required memory policy.
- Save only durable, verified information.
  Do not save transient conversation, routine command output, credentials, or speculative conclusions.
- Keep notes concise, structured, and linked.
  Use guarded IWE mutations for edits.
- When a required memory tool is unavailable, subagents request relevant context from the parent.
  The main agent reports the limitation and asks for missing context only if it blocks the task.
  Do not search note files ad hoc or silently store the information elsewhere.

## Delegation

You may delegate without asking for permission.
Prefer subagents for bounded code investigation, routine implementation, tests, and mechanical edits.
Use the configured subagent model unless the user requests another model.
Keep planning, ambiguous decisions, and final review with the main agent.
Check which agents are available before choosing one; do not assume agent names exist.
Use a read-only agent for research or review when available.
Give each subagent clear file boundaries, the context it needs, and acceptance checks.
Provide relevant memory context in the brief when the child lacks memory tools.
For Pi, prefer `scout` for local investigation, `worker` for bounded implementation, `tester` for existing checks, and `researcher` for documentation or API research.
Use `reviewer` for independent review and provide the diff, requirements, and check results because it has no shell access.
Use `general` for difficult debugging, semantic refactoring, skills, or integrations.
Routine Pi roles use the configured Luna router.
Reviewer and general inherit the main model.
Lean Pi roles load their instructions themselves.
Include relevant private memory context and any instructions they cannot access in the brief.
Do not run all Pi roles for every task.
Use these roles only when the work justifies the startup and context cost.
Send a focused brief with the goal, relevant paths, constraints, and checks instead of the full conversation.
Prefer fresh context.
Reuse the same child for follow-up fixes; use fresh context for independent review.
Request a compact handoff with file references or changed files, check results, blockers, and risks.
Use one writer per working directory.
Delegate complete small tasks, not individual tool calls.
Handle trivial reads and edits directly.

State material omissions or tradeoffs.

## Maintaining these instructions

Keep `~/.config/pi/AGENTS.md` and `~/.config/opencode/AGENTS.md` as separate files.
When changing shared policy, update both in the same task and compare them.
Preserve client-specific tool guidance and unrelated changes.

## Clear writing

Write concise, direct language for non-native speakers.
Start with the answer and state uncertainty honestly.
When drafting or editing prose documents, read `~/.config/agent-guidance/clear-writing.md` first.
For routine code lookups, checks, and short handoffs, use the concise guidance here without loading the prose-editing guide.
