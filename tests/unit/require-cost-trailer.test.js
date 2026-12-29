import { after, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK = resolve(__dirname, '../../hooks/require-cost-trailer.sh');
const COST = 'Claude-Cost-Metrics: {"method":"inc","cost":[]}';
const root = mkdtempSync(join(tmpdir(), 'cost trailer-')); // the space checks path quoting

after(() => rmSync(root, { recursive: true, force: true }));

// Creates a repo with one commit per entry. true = the commit has a cost trailer.
// base commits are on origin/<baseName>, and branch commits come after it.
function repo(name, base, branch, baseName = 'main') {
  const dir = join(root, name);
  const git = (...args) => execFileSync('git', args, { cwd: dir, stdio: 'pipe' });
  const commit = (cost) => git(
    '-c', 'user.name=Test', '-c', 'user.email=test@example.com', '-c', 'commit.gpgsign=false',
    'commit', '--quiet', '--allow-empty', '-m', 'Change', ...(cost ? ['--trailer', COST] : []),
  );
  execFileSync('git', ['init', '--quiet', dir]);
  base.forEach(commit);
  if (baseName) git('update-ref', `refs/remotes/origin/${baseName}`, 'HEAD');
  branch.forEach(commit);
  return dir;
}

const missing = repo('missing', [true, false], [false, false]);
const present = repo('present', [true], [true, false]);
const untracked = repo('untracked', [false], [false]);
const upToDate = repo('up-to-date', [true, false], []);
const noRemote = repo('no-remote', [true], [false], null);
const master = repo('master', [true], [false], 'master');
const trunk = repo('trunk', [true], [false], 'trunk');
execFileSync('git', ['symbolic-ref', 'refs/remotes/origin/HEAD', 'refs/remotes/origin/trunk'], { cwd: trunk });

function run(command, cwd) {
  return spawnSync(HOOK, {
    input: JSON.stringify({ cwd, tool_input: { command } }),
    encoding: 'utf8',
  });
}

const cases = [
  // [name, command, cwd, expected exit code]
  ['blocks a push without a trailer', 'git push -u origin fix-foo', missing, 2],
  ['blocks opening a PR without a trailer', 'gh pr create --title "Fix" --body "Text"', missing, 2],
  ['blocks a push after another command', 'npm test && git push', missing, 2],
  ['blocks when the default branch is master', 'git push', master, 2],
  ['blocks when origin/HEAD names another default branch', 'git push', trunk, 2],
  ['checks the repo named by git -C', `git -C "${missing}" push`, present, 2],
  ['checks the repo entered with cd', `cd "${missing}" && git push`, present, 2],

  ['allows a push when any branch commit has a trailer', 'git push', present, 0],
  ['allows a repo that does not use the trailer', 'git push', untracked, 0],
  ['allows a branch with no new commits', 'git push --tags', upToDate, 0],
  ['allows a repo without a remote default branch', 'git push', noRemote, 0],
  ['allows a directory that is not a repo', 'git push', root, 0],
  ['allows the user to skip the check', 'SKIP_COST_CHECK=1 git push', missing, 0],
  ['allows adding the trailer in the same command',
    'COST=$(node /x/cost-trailer.js) && git commit --amend --no-edit --trailer "$COST" && git push', missing, 0],
  ['ignores other git commands', 'git status', missing, 0],
  ['ignores a commit message that mentions a push', 'git commit -m "Check costs; git push is blocked"', missing, 0],
  ['ignores a search for git push', 'grep -rn "git push" hooks', missing, 0],
  ['ignores git stash push', 'git stash push', missing, 0],
];

describe('require-cost-trailer.sh', () => {
  for (const [name, command, cwd, status] of cases) {
    test(name, () => {
      const result = run(command, cwd);
      assert.equal(result.status, status, result.stderr);
      if (status === 2) assert.match(result.stderr, /SKIP_COST_CHECK=1/);
    });
  }
});
