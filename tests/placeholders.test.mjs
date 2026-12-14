import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readdirSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;

test("uiGlyph names every icon images.mjs draws, and only those", () => {
  const out = mkdtempSync(join(tmpdir(), "roku-images-"));
  execFileSync("node", [join(root, "scripts/images.mjs"), out]);
  const source = readFileSync(join(root, "components/common/ui.brs"), "utf8");
  const names = source.match(/names = \{([^}]*)\}/)?.[1] ?? "";
  const files = new Set([...names.matchAll(/:\s*"(\w+)"/g)].map((m) => m[1]));
  assert.ok(files.size >= 10, "the kinds uiGlyph maps");
  const drawn = readdirSync(out).flatMap((f) => f.match(/^ph-(\w+)\.png$/)?.[1] ?? []);
  assert.deepEqual([...files].sort(), drawn.sort());
});
