# Coding

Always dispatch coding beyond 1–5 line edits to a coder-* agent, on any model. This is a standing request to use subagents.

## Comments

DO add comments that:
- Explain non-obvious code: workarounds, tricky bug fixes, performance tradeoffs, deliberately non-idiomatic patterns
- Clarify dense code: regexes, complex transformations, long reduce/comprehension chains
- Standard doc blocks (JSDoc, JavaDoc, ScalaDoc, docstrings) are fine

DO NOT add comments that merely restate the next line.

## IDE Integration

Use IDE/LSP tools (goToDefinition, findReferences) before Search/Grep/Find.
Fall back to standard tools only if LSP returns no results.
