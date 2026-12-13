// Each detail page offers its controls, and every one of them draws.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (file) => readFileSync(join(root, file), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

const details = read("components/views/DetailsView.brs");
const pages = {
  movie: body(details, "drawMovie"),
  episode: body(details, "drawEpisode"),
  show: body(details, "drawShow"),
  season: body(read("components/views/SeasonView.brs"), "draw"),
  video: body(read("components/views/VideoView.brs"), "redraw"),
};

// A field notifies only when its value changes unless alwaysNotify is
// set, so a button whose text stays "" would never draw.
test("an icon-only button draws: Button's text notifies on every set", () => {
  assert.match(read("components/widgets/Button.xml"), /<field id="text"[^>]*onChange="draw"[^>]*alwaysNotify="true"|<field id="text"[^>]*alwaysNotify="true"[^>]*onChange="draw"/);
});

test("every detail page has Play, Watched and Favorite", () => {
  for (const [page, source] of Object.entries(pages)) {
    assert.match(source, /uiButton\(m\.top, "play"/, page);
    assert.match(source, /watchedControl\(/, page);
    assert.match(source, /favoriteControl\(/, page);
  }
});

test("a show, a season and a channel have an icon-only Shuffle", () => {
  for (const page of ["show", "season"]) assert.match(pages[page], /uiButton\(m\.top, "shuffle", "", "s"/, page);
  assert.match(body(read("components/views/ChannelView.brs"), "onChannel"), /uiButton\(m\.page, "shuffle", "", "s"/);
});

test("a movie, an episode and a video have More, whose menu the page composes from its target", () => {
  for (const page of ["movie", "episode", "video"]) assert.match(pages[page], /togetherRow\([^\n]*, (more|target)\)/, page);
  assert.match(pages.movie, /itemMenuPage\(item, "movie"/);
  assert.match(pages.episode, /itemMenuPage\(item, "episode"/);
  assert.match(pages.video, /itemMenuPage\(v, "video"/);
  const together = read("components/common/together.brs");
  assert.match(body(together, "togetherRow"), /m\.moreTarget\.act = togetherMore/, "the page keeps Start over, Dismiss and Watch together");
  assert.match(body(together, "togetherMore"), /togetherPlay\(0\)[\s\S]*dismiss\(m\.tgItem\)[\s\S]*togetherSelect\(id\)/);
});

test("a movie offers its editions and audio tracks, an episode its audio tracks", () => {
  assert.match(pages.movie, /"Edition"/);
  for (const page of ["movie", "episode"]) assert.match(pages[page], /mediaRows\(\)/, page);
  assert.match(body(details, "mediaRows"), /\["Audio", /);
  assert.match(body(details, "facts"), /r\[0\] = "Audio" and m\.audio\.Count\(\) > 1/, "a menu while there is more than one track");
  assert.match(body(details, "onSelect"), /id = "audio"\s+openAudio\(\)/);
  assert.match(body(details, "onAudioChosen"), /m\.audioTrackId = m\.audio\[event\.getData\(\)\]\.id/);
  assert.match(body(details, "onEditionChosen"), /m\.audioTrackId = invalid/, "another edition's file has its own tracks");
});

test("the chosen audio track is the one the player plays", () => {
  assert.match(body(read("components/common/details.brs"), "play"), /n\.audioTrackId = m\.audioTrackId/);
  assert.match(body(read("components/common/together.brs"), "togetherOpen"), /n\.audioTrackId = m\.audioTrackId/);
});

test("a video's channel opens its page", () => {
  assert.match(pages.video, /uiPanel\(m\.top, "channel"/);
});

// Next and Previous are cards at the foot of the page, not buttons under Play.
test("a movie, an episode and a video show neighbor cards, with no Previous or Next buttons", () => {
  for (const page of ["movie", "episode", "video"]) {
    assert.match(pages[page], /neighborCards\(/, page);
    assert.doesNotMatch(pages[page], /neighborRow\(|upNext/, page);
  }
  const cards = body(read("components/common/neighbors.brs"), "neighborCards");
  assert.match(cards, /uiPanel\(m\.top, n\.id/);
  assert.match(cards, /m\.layout\.Push\(ids\)/, "the remote reaches the cards");
  assert.match(body(details, "onSelect"), /id = "previous" or id = "next"\s+m\.top\.navigate = m\.neighbors\[id\]/);
  assert.match(body(read("components/views/VideoView.brs"), "onKeyEvent"), /m\.current = "previous" or m\.current = "next"[\s\S]*?m\.top\.navigate = m\.neighbors\[m\.current\]/);
  assert.match(body(read("components/views/VideoView.brs"), "onKeyEvent"), /lift\(m\.current\)/, "a card or tile below the screen comes into view");
});

test("a movie, a show, a channel, an episode and a video have For in More, from the menu's one composer", () => {
  const menu = read("components/common/menu.brs");
  assert.match(body(menu, "itemMenuFor"), /t\.forKind = /);
  assert.match(body(menu, "itemMenuFor"), /libraryAdult\(m\.global\.me\.profiles, m\.global\.profileId\)/);
  assert.match(body(menu, "menuAct"), /audience:/);
  assert.match(body(read("components/views/DetailsView.brs"), "onSelect"), /id = "more" and item\.kind = "show"\s+t = itemMenuPage\(item, "show"/);
  assert.match(body(read("components/views/ChannelView.brs"), "onKeyEvent"), /itemMenuFor\(t, m\.channel\)\s+itemMenu\(t\)/);
  assert.match(body(read("components/tasks/ApiTask.brs"), "loadVideo"), /getYouTubeChannel", \{ channelId: r\.data\.channelId \}[\s\S]*?d\.channel = channel\.data/);
});

test("a season's menu, a neighbor episode's and a season page's episode's end with their show's For", () => {
  const onKey = body(details, "onKeyEvent");
  assert.match(onKey, /t = itemMenuSeason\([^\n]*\)[\s\S]*itemMenuFor\(t, m\.d\.item\)\s+itemMenu\(t\)/);
  assert.match(onKey, /if t\.kind = "episode" then itemMenuFor\(t, m\.d\.show\)/);
  assert.match(body(read("components/views/SeasonView.brs"), "onKeyEvent"), /itemMenuFor\(t, m\.d\.show\)\s+itemMenu\(t\)/);
});

test("a channel's controls are Play, Shuffle, Watched, Favorite, then More; Favorite toggles the channel's star", () => {
  const view = read("components/views/ChannelView.brs");
  assert.match(body(view, "onChannel"), /"play"[\s\S]*?"shuffle"[\s\S]*?watchedControl\(m\.page, overall\)\)[\s\S]*?favoriteControl\(m\.page\)[\s\S]*?m\.layout\[0\]\.Push\("favorite"\)[\s\S]*?uiButton\(m\.page, "more"/);
  assert.match(body(view, "onChannel"), /m\.favorite = r\.data\.favorite/);
  assert.match(body(view, "onKeyEvent"), /m\.current = "favorite"\s+favoriteToggle\("channel", m\.channel\.id\)/);
  assert.match(body(read("components/tasks/ApiTask.brs"), "loadChannel"), /favorite: favoriteOf\(a\.profileId, "channel", a\.channelId\)/);
  assert.match(read("components/views/ChannelView.xml"), /common\/favorite\.brs/);
});

test("no More menu offers Audio; it is a row of the facts, for a file of several tracks", () => {
  for (const file of ["components/common/together.brs", "components/common/menu.brs", "components/lib/favorite.brs"]) assert.doesNotMatch(read(file), /label: "Audio"/, file);
});

// A redraw clears the page and the menu with it; the page must not wait on
// a menu that is gone, or every key, Back too, goes to it.
test("a More menu a redraw removed no longer takes the keys", () => {
  assert.match(body(read("components/common/menu.brs"), "itemMenuKey"), /m\.menuNode <> invalid and m\.menuNode\.getParent\(\) = invalid then m\.menuNode = invalid\s+if m\.menuNode = invalid then return false/);
});

test("a More or tile menu opens on its first row, not the For row in force", () => {
  assert.match(body(read("components/common/menu.brs"), "itemMenuShow"), /m\.menuNode\.start = 0[\s\S]*m\.menuNode\.options = options/);
});

test("shuffle, repeat and stop are icon-only on Now playing", () => {
  const view = read("components/views/NowPlayingView.brs");
  for (const id of ["shuffle", "repeat", "stop"]) {
    const calls = [...view.matchAll(new RegExp(`uiButton\\(m\\.top, "${id}", ([^,]+),`, "g"))].map((m) => m[1]);
    assert.ok(calls.length > 0, id);
    for (const text of calls) assert.equal(text, '""', id);
  }
});

test("Home darkens the top of its hero art under the tab bar", () => {
  assert.match(body(read("components/views/HomeView.brs"), "onHome"), /uiArtPoster\(m\.top, 1920, 600[\s\S]*?scrim = uiImage\(m\.top, "fade\.png", 0, 0, 1920, \d+\)[\s\S]*?scrim\.rotation = 3\.14/);
});
