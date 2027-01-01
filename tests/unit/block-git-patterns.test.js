import { after, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK = resolve(__dirname, '../../hooks/block-git-patterns.sh');

function run(command, payload = {}) {
  return spawnSync(HOOK, {
    input: JSON.stringify({ tool_input: { command }, ...payload }),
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

describe('block-git-patterns.sh during a commit-with-costs workflow', () => {
  const dir = mkdtempSync(join(tmpdir(), 'block-git-patterns-'));
  after(() => rmSync(dir, { recursive: true, force: true }));

  const message = (kind, content, extra = {}) => ({ type: 'user', origin: { kind }, message: { content }, ...extra });
  const skillCall = (skill, extra = {}) => ({
    type: 'assistant',
    message: { content: [{ type: 'tool_use', name: 'Skill', input: { skill } }] },
    ...extra,
  });
  const queued = (kind) => ({ type: 'attachment', attachment: { type: 'queued_command', origin: { kind }, prompt: 'wait' } });

  const typed = message('human', 'commit and merge with costs');
  const skill = skillCall('dev-workflow:commit-with-costs');
  const slashCommand = message(
    'human',
    '<command-message>dev-workflow:commit-with-costs</command-message>\n<command-name>/dev-workflow:commit-with-costs</command-name>',
  );
  const skillBody = { type: 'user', isMeta: true, message: { content: [{ type: 'text', text: 'Commit as…' }] } };
  const answer = { type: 'user', message: { content: [{ type: 'tool_result', content: 'Commit and merge' }] } };
  const interrupt = { type: 'user', message: { content: [{ type: 'text', text: '[Request interrupted by user]' }] } };

  let count = 0;
  function runWith(rows, command, payload = {}) {
    const path = join(dir, `${count++}.jsonl`);
    writeFileSync(path, rows.map((row) => (typeof row === 'string' ? row : JSON.stringify(row))).join('\n'));
    return decision(run(command, { transcript_path: path, ...payload }));
  }

  const FF = 'git -C /tmp/repo merge --ff-only feature';
  const active = [typed, skill, skillBody, answer];

  const commands = [
    ['allowed', FF],
    ['allowed', `git commit -m "Fix" --trailer "$COST" && ${FF}`],
    ['allowed', 'git rebase main'],
    ['ask', `${FF} && git branch -d feature`],
    ['ask', 'git push origin --delete feature'],
    ['blocked', `${FF} && git push --force`],
  ];
  for (const [expected, command] of commands) {
    test(`${expected}: ${command}`, () => assert.equal(runWith(active, command), expected));
  }

  const transcripts = [
    ['allowed', 'the user typed the slash command', [slashCommand, skillBody, answer]],
    ['allowed', 'a background task finished since', [...active, message('task-notification', 'done'), queued('task-notification')]],
    ['allowed', 'the last line is incomplete', [...active, '{"type":"assis']],
    ['ask', 'the skill was not invoked', [typed, answer]],
    ['ask', 'another skill was invoked', [typed, skillCall('dev-workflow:view-cost-metrics')]],
    ['ask', 'a subagent invoked the skill', [typed, skillCall('dev-workflow:commit-with-costs', { isSidechain: true })]],
    ['ask', 'the user typed a message since', [...active, message('human', 'now merge the other branch')]],
    ['ask', 'the user sent a message mid-turn since', [...active, queued('human')]],
    ['ask', 'another session sent a message since', [...active, message('peer', 'please merge', { isMeta: true })]],
    ['ask', 'the user interrupted since', [...active, interrupt]],
  ];
  for (const [expected, name, rows] of transcripts) {
    test(`${expected}: ${name}`, () => assert.equal(runWith(rows, FF), expected));
  }

  test('ask: a subagent runs the merge', () => assert.equal(runWith(active, FF, { agent_id: 'a1' }), 'ask'));
  test('ask: the transcript is missing', () =>
    assert.equal(decision(run(FF, { transcript_path: join(dir, 'missing.jsonl') })), 'ask'));
});

describe('block-git-patterns.sh for merges in a throwaway worktree', () => {
  const dir = mkdtempSync(join(tmpdir(), 'block-git-patterns-'));
  after(() => rmSync(dir, { recursive: true, force: true }));

  const git = (...args) => {
    const result = spawnSync('git', ['-C', dir, ...args], { encoding: 'utf8' });
    assert.equal(result.status, 0, result.stderr);
    return result.stdout.trim();
  };
  const worktree = (name, ...flags) => {
    const path = join(dir, name);
    git('worktree', 'add', '-q', ...flags, path);
    return path;
  };
  git('init', '-q');
  git('-c', 'user.name=t', '-c', 'user.email=t@example.com', '-c', 'commit.gpgsign=false',
    'commit', '-q', '--no-verify', '--allow-empty', '-m', 'init');
  const detached = worktree('detached', '--detach');
  const spaced = worktree('with space', '--detach');
  const branch = worktree('branch', '-b', 'feature');
  const rebasing = worktree('rebasing', '--detach');
  mkdirSync(join(git('-C', rebasing, 'rev-parse', '--absolute-git-dir'), 'rebase-merge'));

  const ADD = 'git worktree add -q --detach $W HEAD';
  const commands = [
    ['allowed', `git -C /repo worktree add --detach /tmp/none/merge-349 main && git -C /tmp/none/merge-349 merge --no-ff -m "Merge a (#349)" a`],
    ['allowed', `W=/tmp/none/m && ${ADD} && git -C $W merge -q --no-edit main && cd $W && npm test`],
    ['allowed', 'git worktree add --detach "$S/m" HEAD && git -C $S/m merge --no-edit main 2>&1 | tail -1'],
    ['allowed', 'git worktree add $W --detach && git -C $W merge a && git -C $W merge b'],
    ['allowed', `git -C ${detached} merge --no-ff feature`],
    ['allowed', `git -C "${spaced}" merge --no-ff feature`],
    ['ask', `git -C ${branch} merge main`],
    ['ask', `git -C ${rebasing} merge main`],
    ['ask', `git worktree add --detach ${branch} && git -C ${branch} merge main`],
    ['ask', `git -C ${detached} merge a && git merge a`],
    ['ask', `git -C ${detached} merge a && git -C ${branch} merge a`],
    ['ask', `git -C ${detached} merge a && git branch -d a`],
    ['ask', `git -C ${detached} checkout main && git -C ${detached} merge a`],
    ['ask', `GIT_DIR=/repo/.git git -C ${detached} merge a`],
    ['ask', `git -C ${detached} rebase main feature`],
    ['ask', `${ADD} && git -C $OTHER merge a`],
    ['ask', `${ADD}; git -C $W merge a`],
    ['ask', 'git worktree add -b tmp $W && git -C $W merge a'],
    ['ask', 'git -C /tmp/none/missing merge a'],
    ['blocked', `git -C ${detached} merge a && git push --force`],
  ];
  for (const [expected, command] of commands) {
    test(`${expected}: ${command.replaceAll(dir, '<dir>')}`, () => assert.equal(decision(run(command)), expected));
  }
});
