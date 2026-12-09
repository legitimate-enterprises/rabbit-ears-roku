import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { spawnSync } from "node:child_process";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";

const root = new URL("..", import.meta.url).pathname;
const sources = ["components/views", "components/widgets", "components/common"].flatMap((d) =>
  readdirSync(join(root, d))
    .filter((f) => f.endsWith(".brs"))
    .map((f) => [`${d}/${f}`, readFileSync(join(root, d, f), "utf8")]),
);

test("no screen draws a count badge or a container's resume bar", () => {
  for (const [file, source] of sources) {
    assert.doesNotMatch(source, /uiBadge|libraryBadge|\+ " new"/, file);
    assert.doesNotMatch(source, /libraryNextEpisodeFraction/, file);
  }
  const details = readFileSync(join(root, "components/views/DetailsView.brs"), "utf8");
  const show = details.slice(details.indexOf("sub drawShow"), details.indexOf("sub drawEpisode"));
  assert.doesNotMatch(show, /uiProgress/, "a show's poster and its season tiles carry no bar");
});

test("the watched controls are icon-only dots, never text or a check", () => {
  for (const [file, source] of sources.filter(([file]) => !file.endsWith("watched.brs"))) {
    assert.doesNotMatch(source, /uiButton\([^)]*"watched"/, file);
    assert.doesNotMatch(source, /Mark (all )?(un)?watched"/, file);
    if (file.endsWith("EpisodeItem.brs")) assert.doesNotMatch(source, /check\.png/, file);
  }
  for (const view of ["DetailsView", "SeasonView", "VideoView", "ChannelView"])
    assert.match(readFileSync(join(root, `components/views/${view}.brs`), "utf8"), /watchedControl\(/, view);
});

test("the dot images the marks and the watched button name are drawn", () => {
  const out = mkdtempSync(join(tmpdir(), "images-"));
  const run = spawnSync("node", [join(root, "scripts/images.mjs"), out], { encoding: "utf8" });
  assert.equal(run.status, 0, run.stderr);
  for (const name of ["dot", "dot-half", "dot-ring"]) assert.ok(existsSync(join(out, `${name}.png`)), name);
});
