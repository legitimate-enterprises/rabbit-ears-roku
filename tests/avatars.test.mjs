import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");
const brs = (dir) =>
  readdirSync(join(root, dir), { recursive: true })
    .filter((f) => f.endsWith(".brs"))
    .map((f) => join(dir, f));

test("uiAvatar draws a profile's picture whole: its color, its initial and its Gravatar", () => {
  assert.match(
    read("components/common/ui.brs"),
    /function uiAvatar\([\s\S]*?formatAvatar\(p, size\)[\s\S]*?"disc\.png"[\s\S]*?a\.initial[\s\S]*?MaskGroup[\s\S]*?uiArtPoster\([^)]*uiServerArt\(a\.url\)\)[\s\S]*?end function/,
  );
});

// A profile's color, initial or Gravatar read anywhere else is a view
// drawing its own copy of the picture.
test("no view draws a profile's picture but through uiAvatar", () => {
  const own = new Set(["components/common/ui.brs", "components/lib/format.brs", "components/lib/api.brs"]);
  for (const f of [...brs("components"), ...brs("source")].filter((f) => !own.has(f))) {
    const text = read(f);
    assert.doesNotMatch(text, /formatProfileColor\(|avatarUrl|formatAvatar\(/, f);
    assert.doesNotMatch(text, /Left\([\w.]*name, 1\)/i, f);
  }
});

test("Who's watching, the PIN pad, the browse bar, Preferences, a menu row and the lobby draw it", () => {
  assert.match(read("components/views/WhoView.brs"), /tile = uiAvatar\(m\.top, p, x, 446, 200\)[\s\S]*?uiAvatar\(dialog, p, 220, 48, 120\)/);
  assert.match(read("components/views/TabsView.brs"), /uiAvatar\(m\.bar, profile, ax, 62, 52\)/);
  assert.match(read("components/views/PreferencesView.brs"), /uiAvatar\(m\.head, p, 96, 60, 88\)/);
  assert.match(read("components/widgets/OptionMenu.brs"), /uiAvatar\(row, o\.avatar, 14, 18, 40\)/);
  assert.match(read("components/common/ui.brs"), /function uiChip\([\s\S]*?if person <> invalid[\s\S]*?uiAvatar\(g, person,[\s\S]*?end function/);
  assert.match(read("components/MainScene.brs"), /for each p in togetherPeople\(w\)[\s\S]*?uiAvatar\(m\.banner, togetherFace\(p, m\.global\.me\.profiles\)/);
  assert.match(read("components/common/together.brs"), /uiChip\(card, chips\[i\], "text", "", 56, 26, togetherFace\(m\.tg\.members\[i\], m\.global\.me\.profiles\)\)/);
});
