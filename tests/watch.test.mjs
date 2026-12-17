// A watch change reaches a view through liveTouches or watchedList, never as a
// reload of every view; bsc does not check the scripts a component includes
// for the names its observers are given as strings.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const views = readdirSync(join(root, "components/views"))
  .filter((f) => f.endsWith(".xml"))
  .map((f) => {
    const xml = readFileSync(join(root, "components/views", f), "utf8");
    const uris = [...xml.matchAll(/<script[^>]*uri="([^"]+)"/g)].map((m) => m[1]);
    const source = uris
      .map((u) => readFileSync(join(root, u.startsWith("pkg:/") ? u.slice(5) : `components/views/${u}`), "utf8"))
      .join("\n");
    return { name: f, uris, source };
  });
const watching = views.filter((v) => /observeFieldScoped\("watch", "onWatch"\)/.test(v.source));

test("the views that follow watch changes are the ones the design names", () => {
  assert.deepEqual(
    watching.map((v) => v.name.replace(".xml", "")).sort(),
    ["ArtistView", "ChannelView", "CollectionView", "DetailsView", "GridView", "HomeView", "MediaView", "OccasionView", "PersonView", "PlaylistView", "SearchView", "SeasonView", "VideoView"],
  );
});

test("a view that follows watch changes includes what its handler calls", () => {
  for (const v of watching) {
    assert.ok(v.uris.includes("pkg:/components/lib/live.brs"), v.name);
    assert.match(v.source, /^sub onWatch\(/m, v.name);
    if (/\bwatchedList\(/.test(v.source)) {
      assert.ok(v.uris.includes("pkg:/components/common/watching.brs"), v.name);
      assert.match(v.source, /^sub onWatchRead\(/m, v.name);
      assert.match(v.source, /^sub onUncovered\(/m, v.name);
    }
  }
});

test("no view reloads on a watch change by stateVersion alone, which user actions raise", () => {
  const scene = readFileSync(join(root, "components/MainScene.brs"), "utf8");
  assert.match(scene, /if liveMoves\(events\) then m\.global\.stateVersion/);
  assert.match(scene, /m\.global\.watch = watched/);
});

test("a watch change from elsewhere expires what is kept before the views it reaches read again", () => {
  const scene = readFileSync(join(root, "components/MainScene.brs"), "utf8");
  const subs = scene.split(/^end sub$/m).filter((s) => /m\.global\.watch = /.test(s));
  assert.equal(subs.length, 2, "the batch told at once, and the one held while the player was up");
  for (const s of subs) {
    const expired = s.indexOf("m.global.cacheExpired = ");
    assert.ok(expired >= 0 && expired < s.indexOf("m.global.watch = "), s.match(/^sub \w+/m)[0]);
  }
  const pop = scene.match(/^sub pop\(\)[\s\S]*?^end sub$/m)[0];
  assert.ok(pop.indexOf("m.global.cacheExpired = ") < pop.indexOf("if m.stale"), "a held change expires even when everything loads again");
});
