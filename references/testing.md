# Testing

## Writing Tests

- Factor shared setup, execution, and assertion logic into helpers, fixtures, or base classes.
- Use table-driven / parameterized tests for 6+ input/output combinations of the same function.
- Each test asserts one behavior; name it after that behavior, not the method under test.

## Test Execution

Skip tests when only docs changed, unless the user asks for them.

**Command format:** Always redirect to log with quiet mode (inline output of a failing command is truncated, with no file to recover it from):
- `npm --silent test > test.log 2>&1`
- `mvn --quiet --log-file=target/build.log test 2>&1`

**Scratch files:** Run them with plain `node`, or put them in the project's `tmp/` folder. Never point a test runner's root at `/` or the home folder to reach one.

**Log inspection:** Only if exit code ≠ 0. Don't read on success.
- Search the log for failures first, then read around the matches. Don't read the whole log.
- Don't re-run tests just to see the output again.
- If the log is empty, look for the runner's results file (TAP, JUnit XML, JSON). Check that its timestamp is from this run, since a crash can leave an old one behind.

**Timeouts:** Set a timeout that fits the suite. If a run hangs or is unexpectedly slow, tell the user.
