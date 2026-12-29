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
    'git branch -d -f my-branch',
    'git branch --delete --force my-branch',
    'git push --mirror',
    'git checkout -f',
    'git switch --discard-changes main',
    'git restore .',
    'git restore --source=HEAD~1 .',
    'git restore --staged --worktree .',
    'git stash clear',
    '/usr/bin/git push --force',
    'git -C "/tmp/my repo" push --force',
    'git commit -m "Fix a" && git push --force',
    'bash <<EOF\ngit push --force\nEOF',
  ],
  ask: [
    'git merge feature',
    'git fetch && git merge origin/main',
    'git merge --no-commit feature',
    'git merge --no-ff feature',
    'git merge --no-ff feature && git commit --no-commit',
    'git merge --no-ff --no-commit a && git merge b',
    'git merge --no-ff --no-commit a; git branch -d a',
    'git merge a --no-ff --no-commit; git rebase main',
    'git merge a --no-commit --no-ff; git rebase main',
    'git merge --abort; git rebase main',
    'git rebase main',
    'git branch -d my-branch',
    'git push origin --delete my-branch',
    'git push origin :my-branch',
  ],
  allowed: [
    'git push',
    'git push -u origin fix-foo',
    'git add . && git push origin fix-foo',
    'git status',
    'git log --oneline',
    'git merge-base main HEAD',
    'git merge --no-ff --no-commit feature',
    'git merge --no-commit --no-ff feature',
    'git merge feature --no-ff --no-commit',
    "git fetch -q origin; git status -sb | head; git merge --no-ff --no-commit day-view-stages && git write-tree && git rev-parse 'day-view-stages^{tree}'",
    'git merge --abort',
    'git reset --soft HEAD~1',
    'git clean -n',
    'git checkout -b fix-foo',
    'git checkout -- ./src/a.js',
    'git branch --show-current',
    'git commit -m "Block git push --force and git rebase"',
    'git commit -m "Fix a; git push --force is blocked"',
    "git commit -m 'It'\\''s fixed; git push --force is blocked'",
    'git commit -m "$(cat <<\'EOF\'\nFix\n\ngit rebase now prompts, don\'t worry\nEOF\n)"',
    'git stash push',
    'git restore --staged .',
    'git restore src/a.js',
    'git switch main',
    'git push origin HEAD:main',
  ],
};

describe('block-git-patterns.sh', () => {
  for (const [expected, commands] of Object.entries(cases)) {
    for (const command of commands) {
      test(`${expected}: ${command}`, () => assert.equal(decision(run(command)), expected));
    }
  }
});
