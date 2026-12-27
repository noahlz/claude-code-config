import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK = resolve(__dirname, '../../hooks/block-git-patterns.sh');

function run(command) {
  return spawnSync(HOOK, {
    input: JSON.stringify({ tool_input: { command } }),
    encoding: 'utf8',
  });
}

function decision({ status, stdout }) {
  if (status === 2) return 'blocked';
  assert.equal(status, 0);
  if (!stdout) return 'allowed';
  return JSON.parse(stdout).hookSpecificOutput.permissionDecision;
}

const cases = {
  blocked: [
    'git push --force',
    'git push -f',
    'git push -f origin main',
    'git push origin main --force',
    'git push origin main --force-with-lease=main',
    'git push -uf origin main',
    'git push origin +main',
    'git -C /tmp/repo push --force',
    'npm test && git push --force',
    'timeout 60 git push --force',
    'git push origin main \\\n  --force',
    'git reset --hard HEAD',
    'git checkout -- .',
    'git clean -f',
    'git clean -xfd',
    'git clean -d --force',
    'git branch -D my-branch',
  ],
  ask: [
    'git merge feature',
    'git fetch && git merge origin/main',
    'git rebase main',
    'git branch -d my-branch',
  ],
  allowed: [
    'git push',
    'git push -u origin fix-foo',
    'git add . && git push origin fix-foo',
    'git status',
    'git log --oneline',
    'git merge-base main HEAD',
    'git reset --soft HEAD~1',
    'git clean -n',
    'git checkout -b fix-foo',
    'git checkout -- ./src/a.js',
    'git branch --show-current',
    'git commit -m "Block git push --force and git rebase"',
    'git stash push',
  ],
};

describe('block-git-patterns.sh', () => {
  for (const [expected, commands] of Object.entries(cases)) {
    for (const command of commands) {
      test(`${expected}: ${command}`, () => assert.equal(decision(run(command)), expected));
    }
  }
});
