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
  for (const name of ["dot", "dot-half", "dot-ring", "more"]) assert.ok(existsSync(join(out, `${name}.png`)), name);
});

const together = readFileSync(join(root, "components/common/together.brs"), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

test("a details row is Play, Watched, Favorite, More, with the rest in More's menu", () => {
  const row = body(together, "togetherRow");
  assert.match(row, /for each b in after[\s\S]*togetherButton\("more", "", "s", "more"\)/, "More follows the buttons of after");
  assert.doesNotMatch(row, /togetherButton\("(together|join|leave)"/, "Watch together has no button of its own");
  assert.match(row, /m\.moreRows\.Append\(actions\)[\s\S]*"Watch together"[\s\S]*"Join "[\s\S]*"Leave"/, "Start over and Dismiss lead Watch together's rows");
  assert.match(body(together, "moreActions"), /"start", label: "Start over"[\s\S]*"dismiss", label: "Dismiss"/, "Start over first");
  assert.match(body(together, "onMoreChosen"), /togetherPlay\(0\)[\s\S]*dismiss\(m\.tgItem\)[\s\S]*togetherSelect\(id\)/);
  const after = /after = \[watchedControl\([^\n]*, favoriteControl\(m\.top\)\]\n\s+extra = togetherRow\(row, [^\n]*after, moreActions\(/g;
  const views = ["DetailsView", "VideoView"].map((v) => readFileSync(join(root, `components/views/${v}.brs`), "utf8"));
  assert.equal((views[0].match(after) ?? []).length, 2, "a movie's and an episode's row");
  assert.equal((views[1].match(after) ?? []).length, 1, "a video's row");
  for (const v of views) assert.doesNotMatch(v, /"start", "Start over"|dismissButtons|m\.layout\[0\]\.Push\("start"\)/);
});
