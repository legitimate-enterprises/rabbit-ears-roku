// The player's wiring that only a SceneGraph runtime could show; its rules
// are tested in tests/player_test.brs and tests/library_test.brs.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const player = read("../components/views/PlayerView.brs");
const body = (name) => player.match(new RegExp(`^sub ${name}\\([\\s\\S]*?^end sub`, "m"))?.[0] ?? "";

// onHide leaves the controls up while paused and the timer runs once, so a
// resume that no key press made, as the other viewer's, must start it again.
test("controls left up by a pause fade again once the stream plays", () => {
  const playing = body("onState").match(/if state = "playing"([\s\S]*?)else if/)?.[1] ?? "";
  assert.match(playing, /if m\.overlay\.visible\s+m\.hide\.control = "stop"\s+m\.hide\.control = "start"/);
});

test("the player reads the file's facts, and starts subtitles by the profile's language", () => {
  const api = read("../components/tasks/ApiTask.brs");
  assert.ok(api.includes("p.Append(libraryFileFacts(file))"));
  // A station program without a file still has an audio list to read.
  assert.match(api, /p = \{ stream: r\.data\.stream, onAir: r\.data\.onAir,.*audio: \[\] \}/);
  assert.ok(body("followCaptionMode").includes("playerSubtitleStart(profileActive(m.global.me, m.global.profileId), m.top.params.audioTrackId, m.info, m.stream.sidecars, di.GetCaptionsMode(), di.GetPreferredCaptionLanguage())"));
});

// The captions mode is the Roku's own: only a pick in the player sets it.
test("subtitles follow the Roku's captions mode until the viewer picks one", () => {
  const captions = body("captions");
  assert.ok(captions.includes("playerCaptions(m.subtitle, m.picked, m.stream.sidecars)"));
  assert.ok(captions.includes("if c.mode <> invalid then m.video.globalCaptionMode = c.mode"));
  assert.ok(body("onStarted").includes("if not m.picked then followCaptionMode()"));
  assert.ok(body("onChanged").includes("if changed.captionMode <> invalid and not m.picked then followCaptionMode()"));
  assert.match(body("onChosen"), /m\.subtitle = o\.key\s+m\.picked = true/);
  assert.ok(read("../components/tasks/DeviceWatchTask.brs").includes("changed.captionMode = mode"));
});

test("both players step a tune-in answer through the same lib decision", () => {
  assert.ok(body("onTuned").includes("stationTuneStep(m.station.kind, r,"));
  const music = read("../components/MusicPlayer.brs").match(/^sub onStation\([\s\S]*?^end sub/m)?.[0] ?? "";
  assert.ok(music.includes("stationTuneStep(enumLibraries().music, r,"));
});

// Until the video node has the stream it reads 0; a bar drawn then shows the
// stream's start. A station and a Watch together keep the node's readings.
test("the bar stands at the stream's start until the node plays, outside stations and Watch together", () => {
  const tick = body("tick");
  assert.match(tick, /if m\.station = invalid and m\.tg = invalid\s+bar = playerBarClock\(m\.startMs, at, duration, m\.top\.params\.item\)/);
  assert.ok(tick.indexOf("playerBarClock") < tick.indexOf("if m.scrub <> invalid then at = m.scrub"));
});
