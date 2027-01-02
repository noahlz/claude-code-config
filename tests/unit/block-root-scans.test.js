import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK = resolve(__dirname, '../../hooks/block-root-scans.sh');

// The hook only inspects the text. None of these commands are run.
function run(command) {
  return spawnSync(HOOK, {
    input: JSON.stringify({ tool_input: { command } }),
    encoding: 'utf8',
    env: { ...process.env, HOME: '/Users/me' },
  });
}

const BLOCKED = [
  // Tools rooted at / or home
  'vitest --root /',
  'npx vitest run --root / /tmp/a.test.js',
  'npx vitest -r /',
  'jest --rootDir=/',
  'jest --rootDir="$HOME"',
  // Each search command
  'find ~',
  'find / -name x',
  'find / -name x 2>/dev/null | head',
  'find -L / -type f',
  'find . / -name x',
  '/usr/bin/find / -name x',
  'grep -rn foo /',
  'grep -rnE "a|b" /',
  'grep -r --include "*.js" -e foo /',
  'grep --recursive foo ~',
  'rg foo ~/',
  'rg "a;b" /',
  'rg --files /',
  'fd foo /',
  'fd --search-path / foo',
  'du -sh ~',
  'tree /',
  'ls -laR /',
  // Spellings of the root and home folders
  'find "/" -name x',
  'find /* -name x',
  'find /. -name x',
  'find $HOME -name x',
  'find "${HOME}/" -name x',
  'find /Users -name x',
  'find /Users/me -name x',
  'find /System/Volumes/Data -name x',
  'ls ~/**/*.js',
  // Places a command can appear
  'sudo find / -name x',
  'timeout 10 find / -name x',
  'FOO=1 find / -name x',
  'echo hi; find / -name x',
  'echo hi\nfind / -name x',
  'find \\\n  / -name x',
  'if true; then find / -name x; fi',
  'X=$(find / -name x)',
  'echo "$(find / -name x)"',
  'bash -c "find / -name x"',
  'bash <<EOF\nfind / -name x\nEOF',
  "# don't worry\nfind / -name x",
  // -maxdepth on another command doesn't count
  'find . -maxdepth 1; find / -name x',
  // Started from / or home
  'cd / && find . -name x',
  'cd / && grep -r foo .',
  'cd ~ && rg foo',
  'cd && rg foo',
  'cd / && vitest run',
];

const ALLOWED = [
  'find .',
  'find . -path / -prune',
  'find / -maxdepth 1',
  'find ~ -maxdepth 2 -name x',
  'find ~/projects/app -name x',
  'find /Users/me/projects -name x',
  'ls /',
  'ls -la ~',
  'ls -la ~/',
  'tree -L 1 /',
  'rg foo ~/projects/app',
  'rg foo src',
  // Here / is the pattern
  'rg / src',
  'grep -rn "/" src',
  'grep foo /etc/hosts',
  'echo / | grep /',
  'du -sh ~/projects',
  'vitest run --root .',
  'vitest run --root /Users/me/projects/app',
  // Text that only mentions a command
  'git commit -m "Block find / and rg foo ~"',
  'git commit -F - <<EOF\nBlock this:\nfind / -name x\nEOF',
  'echo "find / -name x"',
  'echo hi # find / -name x',
  // cd elsewhere, or only inside a subshell
  'cd / && cd /tmp/app && find . -name x',
  'cd ~/projects/app && rg foo',
  '(cd / && ls); find . -name x',
  'cd / && ls | grep foo',
  '',
];

describe('block-root-scans.sh', () => {
  for (const command of BLOCKED) {
    test(`blocks ${JSON.stringify(command)}`, () => assert.equal(run(command).status, 2));
  }

  for (const command of ALLOWED) {
    test(`allows ${JSON.stringify(command)}`, () => {
      const { status, stderr } = run(command);
      assert.equal(status, 0, stderr);
      assert.equal(stderr, '');
    });
  }

  test('message names the match and the alternatives', () => {
    const { stderr } = run('find / -name x');
    assert.match(stderr, /'find \/'/);
    assert.match(stderr, /-maxdepth 1/);
    assert.match(stderr, /tmp\//);
  });
});
