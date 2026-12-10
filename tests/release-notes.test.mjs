import { test } from 'node:test'
import { execFileSync } from 'node:child_process'

test('release-notes.sh builds notes from changelog diffs between tags', () => {
  const out = execFileSync('bash', ['scripts/release-notes-test.sh'], { encoding: 'utf8', timeout: 60000 })
  if (out.trim() !== 'ok') throw new Error(out)
})
