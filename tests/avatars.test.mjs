import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");

test("a profile's disc shows the server's copy of its Gravatar over the initial", () => {
  assert.match(read("components/common/ui.brs"), /sub uiAvatar\([\s\S]*?p\.avatarUrl = invalid[\s\S]*?MaskGroup[\s\S]*?uiArtPoster\([^)]*m\.global\.server \+ p\.avatarUrl\)/);
});

test("Who's watching, the PIN pad and the browse bar each draw the avatar", () => {
  assert.match(read("components/views/WhoView.brs"), /function avatar\([\s\S]*?uiAvatar\(g, p, 0, 0, size\)[\s\S]*?end function/);
  assert.match(read("components/views/TabsView.brs"), /initial\.vertAlign = "center"\n\s+uiAvatar\(m\.bar, profile, ax, 62, 52\)/);
});

test("a menu row with a profile draws its disc and avatar, as Preferences' Household does", () => {
  assert.match(read("components/widgets/OptionMenu.brs"), /if o\.avatar <> invalid[\s\S]*?formatProfileColor\(o\.avatar\.color\)[\s\S]*?uiAvatar\(row, o\.avatar, 14, 18, 40\)/);
});
