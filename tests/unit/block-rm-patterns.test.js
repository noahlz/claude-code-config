import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK = resolve(__dirname, '../../hooks/block-rm-patterns.sh');

function run(command) {
  return spawnSync(HOOK, {
    input: JSON.stringify({ tool_input: { command } }),
    encoding: 'utf8',
  });
}

const cases = {
  blocked: [
    'rm -rf /tmp/test',
    'rm -fr /tmp/test',
    'rm -Rf /tmp/test',
    'rm -rfv /tmp/test',
    'rm -vrf /tmp/test',
    'rm -r -f /tmp/test',
    'rm -f -r /tmp/test',
    'rm --recursive --force /tmp/test',
    'rm /tmp/test -rf',
    '/bin/rm -rf /tmp/test',
    'ls | xargs rm -rf',
    'bash -c "rm -rf /tmp/test"',
  ],
  allowed: [
    'rm file.txt',
    'rm -f file.txt',
    'rm -r dir',
    'rm -f a; ls -r',
    'rm -f my-rf-file',
    'docker run --rm -f x -r y',
    'git commit -m "Block rm -rf"',
    'ls -la',
  ],
};

describe('block-rm-patterns.sh', () => {
  for (const [expected, commands] of Object.entries(cases)) {
    for (const command of commands) {
      test(`${expected}: ${command}`, () => assert.equal(run(command).status, expected === 'blocked' ? 2 : 0));
    }
  }
});
