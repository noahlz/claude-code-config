import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK = resolve(__dirname, '../../hooks/block-fable-subagents.sh');
const FABLE = 'claude-fable-5-2';
const OPUS = 'claude-opus-5-6';

// callerModel: model of the session or subagent making the call. undefined = field missing.
function run(toolInput, callerModel) {
  return spawnSync(HOOK, {
    input: JSON.stringify({ tool_name: 'Agent', model: callerModel, tool_input: toolInput }),
    encoding: 'utf8',
  });
}

const cases = [
  // [name, tool_input, caller model, expected exit code]
  ['blocks explicit fable in an Opus session', { subagent_type: 'coder-opus', model: 'fable' }, OPUS, 2],
  ['blocks explicit fable without a caller model', { model: 'fable' }, undefined, 2],
  ['blocks general-purpose inheriting Fable', { subagent_type: 'general-purpose' }, FABLE, 2],
  ['blocks an omitted agent type inheriting Fable', {}, FABLE, 2],
  ['blocks Plan inheriting Fable', { subagent_type: 'Plan' }, FABLE, 2],
  ['blocks an unknown agent inheriting Fable', { subagent_type: 'some-plugin:agent' }, FABLE, 2],
  ['blocks fork in a Fable session', { subagent_type: 'fork' }, FABLE, 2],
  ['blocks fork with an explicit model in a Fable session', { subagent_type: 'fork', model: 'opus' }, FABLE, 2],

  ['allows an explicit non-Fable model in a Fable session', { subagent_type: 'Plan', model: 'opus' }, FABLE, 0],
  ['allows coder-sonnet in a Fable session', { subagent_type: 'coder-sonnet' }, FABLE, 0],
  ['allows Explore in a Fable session', { subagent_type: 'Explore' }, FABLE, 0],
  ['allows inheriting Opus', { subagent_type: 'general-purpose' }, OPUS, 0],
  ['allows fork in an Opus session', { subagent_type: 'fork' }, OPUS, 0],
  ['allows inheritance when the caller model is missing', { subagent_type: 'Plan' }, undefined, 0],
];

describe('block-fable-subagents.sh', () => {
  for (const [name, toolInput, callerModel, status] of cases) {
    test(name, () => assert.equal(run(toolInput, callerModel).status, status));
  }
});
