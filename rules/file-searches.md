# File Searches

Never use `/` or the home folder as the root of a search, test run, or build. This includes paths held in a variable, `cd` to one of them first, and scripts that walk the disk themselves.

- Start from the narrowest folder that could hold the answer: the project, `~/.claude`, one app's folder.
- To find out where something is, list one level at a time (`ls`, `find <dir> -maxdepth 1`) or ask a tool that knows (`command -v`, `brew --prefix`, `npm root -g`).
- If only a full scan would answer the question, ask the user to run it.

A hook blocks the common forms. Don't reword a blocked command to get past it.
