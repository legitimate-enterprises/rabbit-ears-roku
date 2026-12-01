import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const tabs = read("../components/views/TabsView.brs");
const prefs = read("../components/views/PreferencesView.brs");

test("a Home row's action saves the whole list with setProfilePreferences", () => {
  assert.match(body(prefs, "choose"), /m\.homeSave = save[\s\S]*?netCall\("setProfilePreferences", \{ profileId: m\.profile\.id \}, \{\}, m\.homeSave\.body, "onHomeSaved"\)/);
  assert.match(body(read("../components/lib/profile.brs"), "profileChoiceSave"), /return \{ body: \{ homeRows: change\.rows \}, rows: change\.rows/);
});

test("a saved Home row list replaces the profile's and Home asks for itself again", () => {
  const saved = body(prefs, "onHomeSaved");
  // A queued save answers before the server has it, with no body: the list saved is the whole list.
  assert.match(saved, /s = m\.homeSave[\s\S]*?p\.AddReplace\("homeRows", s\.rows\)/);
  assert.match(body(tabs, "preferencesClosed"), /FormatJson\(homeRowsOf\(m\.profile\)\) <> m\.homeShown[\s\S]*?m\.page\.removeChild\(v\)\s+m\.views\.Delete\("Home"\)\s+if m\.tabs\[m\.tab\] = "Home" then show\(m\.tab\)/);
});

test("Preferences is a view the profile menu pushes, and Back from it reopens the menu on it", () => {
  assert.match(body(tabs, "onProfileChosen"), /label = "Preferences"[\s\S]*?m\.homeShown = FormatJson\(homeRowsOf\(m\.profile\)\)[\s\S]*?m\.top\.navigate = \{ to: "details", view: "PreferencesView" \}/);
  assert.match(body(tabs, "onFocus"), /m\.homeShown <> invalid[\s\S]*?preferencesClosed\(\)/);
  assert.match(body(tabs, "preferencesClosed"), /m\.homeShown = invalid\s+openProfile\(1\)/);
  assert.doesNotMatch(tabs, /openPreferences|openHomeRows|openHomeActions|setProfilePreferences/);
});

test("a saved hide reloads the tabs through hideVersion, as one saved elsewhere does", () => {
  assert.match(body(prefs, "onHideSaved"), /p\.AddReplace\("hideKidsContent", m\.hide\)[\s\S]*?m\.global\.hideVersion = m\.global\.hideVersion \+ 1/);
});
