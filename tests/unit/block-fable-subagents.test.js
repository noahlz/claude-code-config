import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK = resolve(__dirname, '../../hooks/block-fable-subagents.sh');
const FABLE = 'claude-fable-5-2';
const OPUS = 'claude-opus-5-6';

let dir;
before(() => { dir = mkdtempSync(join(tmpdir(), 'fable-hook-')); });
after(() => rmSync(dir, { recursive: true, force: true }));

// sessionModels: model of each assistant message, oldest first. null = no transcript file.
function run(toolInput, sessionModels) {
  const transcript = join(dir, 'transcript.jsonl');
  rmSync(transcript, { force: true });
  if (sessionModels) {
    const lines = sessionModels.map((model) => JSON.stringify({ type: 'assistant', message: { model } }));
    writeFileSync(transcript, [JSON.stringify({ type: 'user' }), ...lines].join('\n') + '\n');
  }
  return spawnSync(HOOK, {
    input: JSON.stringify({ tool_name: 'Agent', transcript_path: transcript, tool_input: toolInput }),
    encoding: 'utf8',
  });
}

const cases = [
  // [name, tool_input, session models, expected exit code]
  ['blocks explicit fable in an Opus session', { subagent_type: 'coder-opus', model: 'fable' }, [OPUS], 2],
  ['blocks explicit fable without a transcript', { model: 'fable' }, null, 2],
  ['blocks general-purpose inheriting Fable', { subagent_type: 'general-purpose' }, [FABLE], 2],
  ['blocks an omitted agent type inheriting Fable', {}, [FABLE], 2],
  ['blocks Plan inheriting Fable', { subagent_type: 'Plan' }, [FABLE], 2],
  ['blocks an unknown agent inheriting Fable', { subagent_type: 'some-plugin:agent' }, [FABLE], 2],
  ['blocks fork in a Fable session', { subagent_type: 'fork' }, [FABLE], 2],
  ['blocks fork with an explicit model in a Fable session', { subagent_type: 'fork', model: 'opus' }, [FABLE], 2],
  ['blocks after a switch from Opus to Fable', { subagent_type: 'Plan' }, [OPUS, FABLE], 2],
  ['ignores synthetic messages when finding the model', { subagent_type: 'Plan' }, [FABLE, '<synthetic>'], 2],

  ['allows an explicit non-Fable model in a Fable session', { subagent_type: 'Plan', model: 'opus' }, [FABLE], 0],
  ['allows coder-sonnet in a Fable session', { subagent_type: 'coder-sonnet' }, [FABLE], 0],
  ['allows Explore in a Fable session', { subagent_type: 'Explore' }, [FABLE], 0],
  ['allows inheriting Opus', { subagent_type: 'general-purpose' }, [OPUS], 0],
  ['allows fork in an Opus session', { subagent_type: 'fork' }, [OPUS], 0],
  ['allows after a switch from Fable to Opus', { subagent_type: 'Plan' }, [FABLE, OPUS], 0],
  ['allows inheritance when the transcript is missing', { subagent_type: 'Plan' }, null, 0],
];

describe('block-fable-subagents.sh', () => {
  for (const [name, toolInput, models, status] of cases) {
    test(name, () => assert.equal(run(toolInput, models).status, status));
  }
});
