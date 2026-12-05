import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

test("the package carries the root changelog where What's new reads it", () => {
  assert.match(read("../Makefile"), /^\tzip -qr build\/rabbit-ears\.zip [^\n]*\bchangelog-roku\.json\b/m);
  assert.match(read("../components/views/WhatsNewView.brs"), /changelogEntries\(ReadAsciiFile\("pkg:\/changelog-roku\.json"\)\)/);
});

test("What's new in Preferences opens its view, which Back leaves", () => {
  const prefs = read("../components/views/PreferencesView.brs");
  assert.match(body(prefs, "enter"), /"What's new"[\s\S]*?m\.top\.navigate = \{ to: "details", view: "WhatsNewView" \}/);
  assert.match(body(prefs, "draw"), /version: CreateObject\("roAppInfo"\)\.GetVersion\(\)/);
  assert.doesNotMatch(body(read("../components/views/WhatsNewView.brs"), "onKeyEvent"), /"back"/);
});
