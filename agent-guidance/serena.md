# Serena

Use available semantic tools for supported code; read only needed symbol bodies.
Pi exposes `serena_*` through pi-serena, without `initial_instructions` or `replace_in_files`.
Other clients may expose more tools; do not request absent ones.

- Start with `get_symbols_overview` for a file, `find_symbol` for a named symbol.
  Use `include_body` or supported `include_info` for bodies/types.
- Trace definitions with `find_declaration`, callers with `find_referencing_symbols`, and interfaces with `find_implementations`.
  Check callers before behavior changes or renames.
- Read `initial_instructions` once when available and not already in context.
  `get_diagnostics_for_file` reports editor diagnostics, not runtime correctness.
- Prefer `rename_symbol` for renames.
  When available, use `replace_symbol_body` for whole symbols and `insert_before_symbol`/`insert_after_symbol` for adjacent code; use targeted text edits for small changes.
- Use `safe_delete_symbol` for authorized deletion when available; resolve returned references rather than forcing.
  No references does not rule out dynamic/external callers.
- Use `replace_content` for one file or `replace_in_files` when available for scoped repeated edits; preview/count first.
  Use `search_for_pattern` for non-symbol text when suitable.

Confirm scope and preserve unrelated edits.
If semantic tools are unavailable or incomplete, use permitted file/text search and narrow reads; report material coverage limits.
