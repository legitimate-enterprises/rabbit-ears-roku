import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const player = readFileSync(new URL("../components/views/PlayerView.brs", import.meta.url), "utf8");
const body = (name) => player.match(new RegExp(`^sub ${name}\\([\\s\\S]*?^end sub`, "m"))?.[0] ?? "";

// onHide leaves the controls up while paused and the timer runs once, so a
// resume that no key press made, as the other viewer's, must start it again.
test("controls left up by a pause fade again once the stream plays", () => {
  assert.match(body("onState"), /if state = "playing"\s+m\.played = true\s+if m\.overlay\.visible\s+m\.hide\.control = "stop"\s+m\.hide\.control = "start"\s+end if/);
});

// The audio list is the file's tracks, which the subtitle rule and the Audio row read.
test("the player knows the file's audio tracks, and starts subtitles by the profile's language", () => {
  const api = readFileSync(new URL("../components/tasks/ApiTask.brs", import.meta.url), "utf8");
  assert.match(api, /if t\.kind = "audio" then p\.audio\.Push\(t\)/);
  assert.match(api, /p = \{ stream: r\.data\.stream, onAir: r\.data\.onAir, source: \{\}, subtitles: \[\], chapters: \[\], audio: \[\] \}/);
  assert.match(body("followCaptionMode"), /playerSubtitleStart\(profileActive\(m\.global\.me, m\.global\.profileId\), m\.top\.params\.audioTrackId, m\.info, m\.stream\.sidecars, di\.GetCaptionsMode\(\), di\.GetPreferredCaptionLanguage\(\)\)/);
});

// The captions mode is the Roku's own: only a pick in the player sets it.
test("subtitles follow the Roku's captions mode until the viewer picks one", () => {
  assert.match(body("captions"), /playerCaptions\(m\.subtitle, m\.picked, m\.stream\.sidecars\)[\s\S]*if c\.mode <> invalid then m\.video\.globalCaptionMode = c\.mode/);
  assert.match(body("onStarted"), /load\(r\.data\.stream, m\.tg <> invalid\)\s+if not m\.picked then followCaptionMode\(\)/);
  assert.match(body("onChanged"), /if changed\.captionMode <> invalid and not m\.picked then followCaptionMode\(\)/);
  assert.match(player, /m\.subtitle = o\.key\s+m\.picked = true/);
  const watch = readFileSync(new URL("../components/tasks/DeviceWatchTask.brs", import.meta.url), "utf8");
  assert.match(watch, /changed\.captionMode = mode/);
});
