// Search's Options key opens the menu Music's Songs view opens on a song.
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;

test("the options key on a song in Search opens that song's menu", () => {
  mkdirSync(join(root, "build/tests"), { recursive: true });
  // SearchView's state with one Songs row focused; netLoad records the
  // menu's first request, the song's star, instead of sending it.
  writeFileSync(
    join(root, "build/tests/search-stub.brs"),
    `function searchOptions(kind as string, item as object) as object
    m.global = { me: { profiles: [{ id: "p1", kid: false }] }, profileId: "p1" }
    m.current = "results"
    m.sections = [{ kind: kind, items: [item] }]
    m.results = { rowItemFocused: [0, 0] }
    m.states = {}
    m.progress = {}
    m.menuNode = invalid
    m.menuTarget = invalid
    m.loaded = invalid
    taken = sectionsMenuKey("options")
    return { taken: taken, target: m.menuTarget, loaded: m.loaded }
end function

sub netLoad(name as string, args as object, callback as string)
    m.loaded = { name: name, args: args, callback: callback }
end sub
`,
  );
  const song = '{ id: "s1", title: "Song", artistId: "a1", artistName: "Artist", albumId: "b1", albumTitle: "Album", albumArtistId: "a2" }';
  const v = brsValues({ r: `searchOptions("songs", ${song})`, songs: `itemMenuOf("songs", ${song})` }, [
    "components/common/ui.brs",
    "components/common/menu.brs",
    "components/common/sections.brs",
    "build/tests/search-stub.brs",
  ]);
  assert.equal(v.r.taken, true);
  assert.equal(v.r.target.kind, "song");
  assert.equal(v.r.target.item.id, "s1");
  assert.deepEqual(v.r.target.artist, v.songs.artist);
  assert.deepEqual(v.r.target.album, v.songs.album);
  assert.deepEqual(v.r.loaded, { name: "favorite", args: { profileId: "p1", kind: "song", itemId: "s1" }, callback: "onItemMenuFavorite" });
});
