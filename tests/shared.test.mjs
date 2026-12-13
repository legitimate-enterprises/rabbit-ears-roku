import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;

// Every view that makes a playlist's tile captions it with playlistCaption(x).
test("every playlist tile tells TileItem whether it is shared", () => {
  const dir = join(root, "components/views");
  const views = readdirSync(dir)
    .filter((f) => f.endsWith(".brs"))
    .filter((f) => readFileSync(join(dir, f), "utf8").includes("playlistCaption(x)"));
  assert.ok(views.length >= 2, "the views that make playlist tiles");
  for (const file of views) assert.match(readFileSync(join(dir, file), "utf8"), /shared: [^,}]*x\.shared/, file);
});

test("TileItem draws the badges tileBadges names, Shared from users.png", () => {
  assert.match(readFileSync(join(root, "components/widgets/TileItem.brs"), "utf8"), /tileBadges\(c\.shared, c\.smart\)/);
  assert.match(readFileSync(join(root, "components/lib/badges.brs"), "utf8"), /shared[\s\S]*"users\.png"/);
});

test("playlist and station tiles tell TileItem whether they are smart", () => {
  for (const file of ["components/views/GridView.brs", "components/views/MediaView.brs", "components/common/stations.brs"])
    assert.match(readFileSync(join(root, file), "utf8"), /smart: [^,}]*\.smart = true/, file);
});

test("a smart list's own screen marks it with smart.png, not the word", () => {
  const view = readFileSync(join(root, "components/views/PlaylistView.brs"), "utf8");
  assert.match(view, /icon: "smart"/);
  assert.doesNotMatch(readFileSync(join(root, "components/lib/playlist.brs"), "utf8"), /"Smart"/);
});

// The router calls close on every view it drops; an observer of a global
// field would otherwise keep the view alive.
test("the sign-in views stop observing global fields when the router drops them", () => {
  for (const name of ["SignInView", "LinkView", "WhoView"]) {
    const source = readFileSync(join(root, `components/views/${name}.brs`), "utf8");
    assert.match(readFileSync(join(root, `components/views/${name}.xml`), "utf8"), /<function name="close" \/>/, name);
    const close = /^function close\(\).*?^end function/ms.exec(source)?.[0] ?? "";
    const fields = [...source.matchAll(/m\.global\.observeFieldScoped\("(\w+)"/g)].map((m) => m[1]);
    assert.ok(fields.length, name);
    for (const f of fields) assert.match(close, new RegExp(`m\\.global\\.unobserveFieldScoped\\("${f}"\\)`), `${name} ${f}`);
  }
});

test("Now Playing's left and right change track, as on tvOS, and no key seeks the music", () => {
  const view = readFileSync(join(root, "components/views/NowPlayingView.brs"), "utf8");
  assert.match(view, /m\.current = "seek" and \(key = "left" or key = "right"\)\s+m\.music\.command = \{ op: uiPick\(key = "left", "previous", "next"\) \}/);
  assert.doesNotMatch(view, /op: "seek"/);
  assert.doesNotMatch(readFileSync(join(root, "components/MusicPlayer.brs"), "utf8"), /c\.op = "seek"/);
});

// A profile's watch states run to thousands, 200 a page.
test("a details page reads no more than one page of the profile's watch states outside the title", () => {
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8");
  const details = /^function loadDetails\(.*?^end function/ms.exec(task)?.[0] ?? "";
  assert.ok(details);
  assert.doesNotMatch(details, /(?:statesById|decorStates)\(a\.profileId\)|parentId = invalid/);
  const recent = /^function recentStates\(.*?^end function/ms.exec(task)?.[0] ?? "";
  assert.match(recent, /send\("listWatchStates", \{ profileId: profileId \}, \{ limit: 200 \}\)/);
});

// Movies and TV both stay open under the tabs, and a library runs to
// thousands of titles.
test("a watch-state change has only the grid on screen read its states again, not its titles", () => {
  const grid = readFileSync(join(root, "components/views/GridView.brs"), "utf8");
  const handler = /^sub onListingVersion\(.*?^end sub/ms.exec(grid)?.[0] ?? "";
  assert.match(handler, /"libraryVersion"\s+load\(\)/);
  assert.match(handler, /"stateVersion"\s+reloadStates\(\)/);
  const reload = /^sub reloadStates\(.*?^end sub/ms.exec(grid)?.[0] ?? "";
  assert.match(reload, /m\.stale = not m\.top\.visible/);
  assert.match(reload, /netLoad\("gridStates"/);
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8");
  assert.match(task, /r\.load = "gridStates"\s+result = loadGridStates\(a\)/);
  const load = /^function loadGridStates\(.*?^end function/ms.exec(task)?.[0] ?? "";
  assert.ok(load);
  assert.doesNotMatch(load, /listItems|genresOf|loadGenre/);
});

// tvOS's Sort menu: the sorts, then Reverse order, remembered with the sort.
test("every sort menu has Reverse order, stored next to the sort", () => {
  const bar = readFileSync(join(root, "components/common/bar.brs"), "utf8");
  const open = /^sub openSort\(.*?^end sub/ms.exec(bar)?.[0] ?? "";
  assert.match(open, /label: "Reverse order", id: "reverse", box: barReversed\(\)/);
  const chosen = /^sub onBarChosen\(.*?^end sub/ms.exec(bar)?.[0] ?? "";
  assert.match(chosen, /barSort\(barSorted\(\), not barReversed\(\)\)/);
  for (const view of ["GridView", "MediaView"]) {
    const source = readFileSync(join(root, `components/views/${view}.brs`), "utf8");
    assert.match(source, /^function barReversed\(\) as boolean/m, view);
    assert.match(source, /^sub barSort\(sort as string, reversed as boolean\)/m, view);
    assert.match(source, /\+ "\.reversed"/, view);
  }
  const grid = readFileSync(join(root, "components/views/GridView.brs"), "utf8");
  assert.match(grid, /librarySort\(list, m\.sort, m\.data\.states, m\.data\.progress, m\.reversed\)/);
  const media = readFileSync(join(root, "components/views/MediaView.brs"), "utf8");
  assert.doesNotMatch(media, /\["oldest", "Oldest"\]/, "Oldest is Newest reversed");
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8");
  const load = /^function loadMedia\(.*?^end function/ms.exec(task)?.[0] ?? "";
  assert.match(load, /q\.sort = "oldest"/);
  assert.match(load, /libraryReversed\(data\.items, a\.sort\)/);
});

// A task's response is invalid until it is first set, and an error raised in
// the catch stops the app.
test("a load that fails before it answers still answers as unreadable, and genres read libraries through libraryIdsOf", () => {
  const task = readFileSync(join(root, "components/tasks/ApiTask.brs"), "utf8");
  const work = /^sub work\(.*?^end sub/ms.exec(task)?.[0] ?? "";
  assert.match(work, /if m\.top\.response = invalid or m\.top\.response\.Count\(\) = 0 then/);
  const genres = /^function genresOf\(.*?^end function/ms.exec(task)?.[0] ?? "";
  assert.match(genres, /for each libraryId in libraryIdsOf\(items\)/);
  assert.doesNotMatch(genres, /\.libraryId/);
});
