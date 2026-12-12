import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

// The query names an operation takes, from its block of the spec.
function specParams(yaml, op) {
  const start = yaml.indexOf(`operationId: ${op}\n`);
  assert.ok(start >= 0, op);
  const block = yaml.slice(start, yaml.indexOf("responses:", start));
  return new Set([...block.matchAll(/- name: (\w+)/g)].map((m) => m[1]));
}

test("YouTube's filters ask listYouTubeVideos by the spec's names", () => {
  const params = specParams(read("../openapi.yaml"), "listYouTubeVideos");
  const media = body(read("../components/tasks/ApiTask.brs"), "loadMedia");
  for (const [filter, name] of [["unwatched", "unwatched"], ["progress", "inProgress"]]) {
    assert.ok(params.has(name), name);
    assert.match(media, new RegExp(`on\\.DoesExist\\("${filter}"\\) then q\\.AddReplace\\("${name}", true\\)`));
  }
  assert.ok(params.has("channelId"));
  assert.match(media, /q\.AddReplace\("channelId", a\.filterId\)/);
});

test("Favorites keeps only the list's own kind, from every page", () => {
  const media = body(read("../components/tasks/ApiTask.brs"), "loadMedia");
  assert.match(media, /if on\.DoesExist\("favorites"\) or reversed then max = 0/);
  assert.match(media, /favoritesOnly\(r\.data, a\.profileId, \{ albums: "album", artists: "artist", songs: "song" \}\[a\.chip\]\)/);
  assert.match(media, /favoritesOnly\(r\.data, a\.profileId, "video"\)/);
  assert.match(media, /favoritesOnly\(data\.items, a\.profileId, "channel"\)/);
  assert.match(body(read("../components/tasks/ApiTask.brs"), "favoritesOnly"), /sendAll\("listFavorites", \{ profileId: profileId \}, \{ kind: kind \}\)/);
});

test("each list's sort is kept per profile, and no filter is kept", () => {
  for (const view of ["GridView", "MediaView"]) {
    const source = read(`../components/views/${view}.brs`);
    assert.match(source, /librarySortKey\(m\.top\.params\.kind, m\.global\.profileId, /, view);
    assert.doesNotMatch(source, /Write\([^)]*(m\.on|m\.pick)/, view);
  }
  assert.doesNotMatch(read("../components/views/GridView.brs"), /\.Write\(chip/);
});

test("Favorites is a filter, not a tab", () => {
  assert.ok(!existsSync(new URL("../components/views/FavoritesView.xml", import.meta.url)));
  assert.doesNotMatch(read("../components/views/TabsView.brs"), /Favorites/);
  assert.doesNotMatch(read("../components/lib/library.brs"), /tabs\.Push\("Favorites"\)/);
});
