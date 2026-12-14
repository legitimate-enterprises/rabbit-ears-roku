// Evaluates BrightScript expressions under brs, with every library in
// components/lib loaded as tests/brs.test.mjs loads them, and any extra
// files, so a node test reads the app's values rather than its source text.
import { spawnSync } from "node:child_process";
import { mkdtempSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const lib = readdirSync(join(root, "components/lib")).map((f) => join(root, "components/lib", f));

// brsValues({ name: "expression" }, ["components/common/ui.brs"]) is
// { name: value }, each value as FormatJson gives it.
export function brsValues(exprs, extra = []) {
  // brs loads every component under its working directory; this one has none.
  const dir = mkdtempSync(join(tmpdir(), "roku-brs-"));
  try {
    const main = join(dir, "main.brs");
    const fields = Object.entries(exprs).map(([k, e]) => `"${k}": ${e}`);
    writeFileSync(main, `sub Main()\n    print FormatJson({ ${fields.join(", ")} })\nend sub\n`);
    const run = spawnSync(join(root, "node_modules/.bin/brs"), [...lib, ...extra.map((f) => join(root, f)), main], {
      cwd: dir,
      encoding: "utf8",
      timeout: 60000,
    });
    if (run.status !== 0 || run.stderr.trim()) throw new Error(`brs failed: ${run.stderr}`);
    return JSON.parse(run.stdout.trim().split("\n").pop());
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}
