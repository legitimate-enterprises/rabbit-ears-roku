// The queries, sorts and Favorites kinds themselves are tested in brs
// (library_test); these check the spec names them and the screens use them.
import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const tasks = readdirSync(new URL("../components/tasks/", import.meta.url))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => read(`../components/tasks/${f}`))
  .join("\n");
// The views that keep a sort, as bar.brs asks of them.
const sorted = readdirSync(new URL("../components/views/", import.meta.url))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => [f, read(`../components/views/${f}`)])
  .filter(([, source]) => /^sub barSort\(/m.test(source));

// The query names an operation takes, from its block of the spec.
function specParams(yaml, op) {
  const start = yaml.indexOf(`operationId: ${op}\n`);
  assert.ok(start >= 0, op);
  const block = yaml.slice(start, yaml.indexOf("responses:", start));
  return new Set([...block.matchAll(/- name: (\w+)/g)].map((m) => m[1]));
}

test("YouTube's filters ask listYouTubeVideos by the spec's names", () => {
  const params = specParams(read("../openapi.yaml"), "listYouTubeVideos");
  // The names libraryVideoQuery sends, as library_test asserts them.
  for (const name of ["channelId", "unwatched", "inProgress"]) assert.ok(params.has(name), name);
  assert.match(body(tasks, "loadMedia"), /libraryVideoQuery\(/);
});

test("Favorites keeps only the list's own kind, from every page", () => {
  const media = body(tasks, "loadMedia");
  assert.match(media, /libraryMediaQuery\(/);
  const calls = [...media.matchAll(/favoritesOnly\([^\n]*\)/g)].map((m) => m[0]);
  assert.ok(calls.length > 0);
  for (const call of calls) assert.match(call, /libraryFavoriteKind\(a\.chip\)/);
  assert.match(body(tasks, "favoritesOnly"), /sendAll\("listFavorites", \{ profileId: profileId \}, \{ kind: kind \}\)/);
});

test("each list's sort is kept per profile, and no filter is kept", () => {
  assert.ok(sorted.length > 0);
  for (const [view, source] of sorted) {
    assert.match(source, /registrySortKey\(m\.top\.params\.kind, m\.global\.profileId, /, view);
    assert.doesNotMatch(source, /Write\([^)]*(m\.on|m\.pick)/, view);
  }
  assert.doesNotMatch(read("../components/views/GridView.brs"), /\.Write\(chip/);
});

test("Favorites is a filter, not a tab", () => {
  assert.ok(!existsSync(new URL("../components/views/FavoritesView.xml", import.meta.url)));
  const tabs = read("../components/views/TabsView.brs");
  assert.match(tabs, /m\.tabs = libraryTabs\(/);
  assert.doesNotMatch(tabs, /Favorites/);
});
