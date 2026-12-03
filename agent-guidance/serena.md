# Serena operations

When Serena is available to this agent and its language server supports the file, use `get_symbols_overview` and `find_symbol` to navigate it instead of reading the whole file.
Use `find_declaration` to trace a symbol, `find_referencing_symbols` to find references, and `find_symbol` or `find_declaration` with `include_info` for hover-like type information.
Read only the symbol bodies needed for the task.

When Serena tools are available, choose the operation that matches the task:

  | Task                                 | Serena tool and usage                                                                                                                                                                                                               |
  | ------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
  | Initialize a coding session          | Read `initial_instructions` once unless its manual is already in context.                                                                                                                                                           |
  | Trace interfaces or abstract methods | Use `find_implementations` to locate concrete implementations.                                                                                                                                                                      |
  | Inspect editor errors                | Use `get_diagnostics_for_file` for the affected file or line range. Diagnostics do not replace relevant runtime checks.                                                                                                             |
  | Replace a whole function or class    | Use `replace_symbol_body`. For a few lines inside a symbol, prefer a targeted text edit.                                                                                                                                            |
  | Add code beside a symbol             | Use `insert_before_symbol` or `insert_after_symbol` instead of rewriting the file.                                                                                                                                                  |
  | Rename a code symbol                 | Use `rename_symbol` for reference-aware changes rather than text replacement.                                                                                                                                                       |
  | Remove an authorized symbol          | Use `safe_delete_symbol`; if references are returned, resolve them rather than forcing deletion. No references does not prove absence of dynamic or external callers.                                                               |
  | Make repeated text edits             | Use `replace_content` for one file or `replace_in_files` for several. Scope paths narrowly. Preview ambiguous replacements with `dry_run`, then apply selected `occurrence_ids`; use `expected_count` for unambiguous bulk changes. |
  | Search non-symbol text               | Use `search_for_pattern` for scoped text searches when it is more suitable than the available grep tool.                                                                                                                            |
