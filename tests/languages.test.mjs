import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(`../${p}`, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const prefs = read("components/views/PreferencesView.brs");
const details = read("components/views/DetailsView.brs");

test("Preferences asks for the library's languages once and draws again with them", () => {
  assert.match(body(prefs, "init"), /netCall\("listTrackLanguages", \{\}, \{\}, invalid, "onLanguages"\)/);
  assert.match(body(prefs, "onLanguages"), /if r\.ok then m\.languages = r\.data\s+draw\(\)/);
});

test("Preferences hands the profile's languages and the library's to its rows", () => {
  const draw = body(prefs, "draw");
  assert.match(draw, /audioLanguage: profileLanguage\(m\.profile\.audioLanguage\), subtitleLanguage: profileLanguage\(m\.profile\.subtitleLanguage\), languages: m\.languages/);
});

test("a saved language is kept on the profile as a skip amount is, and says why a save failed", () => {
  assert.match(body(prefs, "onSkipSaved"), /p\.Append\(s\.body\)/);
  assert.match(body(prefs, "choose"), /m\.skipSave = save[\s\S]*?"onSkipSaved"/);
});

test("the Audio row and menu name the track that plays, by the profile's language", () => {
  assert.match(body(details, "audioPlaying"), /playerAudioPlaying\(m\.audio, m\.audioTrackId, profileLanguage\(profileActive\(m\.global\.me, m\.global\.profileId\)\.audioLanguage\)\)/);
  assert.match(body(details, "mediaRows"), /playing = audioPlaying\(\)[\s\S]*?formatAudio\(playing\)/);
  assert.match(body(details, "openAudio"), /checked: playing <> invalid and t\.id = playing\.id/);
  for (const lib of ["player", "profile"]) assert.match(read("components/views/DetailsView.xml"), new RegExp(`lib/${lib}\\.brs`));
});
