import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const tabs = read("../components/views/TabsView.brs");

test("a Home row's action saves the whole list with setProfilePreferences", () => {
  assert.match(body(tabs, "onProfileChosen"), /profileHomeChange\(rows, m\.homeRow, label\)[\s\S]*?netCall\("setProfilePreferences", \{ profileId: m\.profile\.id \}, \{\}, \{ homeRows: m\.homeSave\.rows \}, "onHomeSaved"\)/);
});

test("a saved Home row list replaces the profile's and Home asks for itself again", () => {
  const saved = body(tabs, "onHomeSaved");
  // A queued save answers before the server has it, with no body: the list saved is the whole list.
  assert.match(saved, /s = m\.homeSave[\s\S]*?p\.AddReplace\("homeRows", s\.rows\)/);
  assert.match(saved, /m\.page\.removeChild\(v\)\s+m\.views\.Delete\("Home"\)\s+if m\.tabs\[m\.tab\] = "Home" then show\(m\.tab\)/);
});
