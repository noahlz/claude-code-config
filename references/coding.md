# Coding

## Comments

DO add comments that:
- Explain non-obvious code: workarounds, tricky bug fixes, performance tradeoffs, deliberately non-idiomatic patterns
- Clarify dense code: regexes, complex transformations, long reduce/comprehension chains
- Standard doc blocks (JSDoc, JavaDoc, ScalaDoc, docstrings) are fine

DO NOT add comments that merely restate the next line.

## IDE Integration

For symbol lookups in code, prefer IDE/LSP tools (goToDefinition, findReferences) over text search.
