import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const sent = /apiClientHeaders\(CreateObject\("roAppInfo"\), CreateObject\("roDeviceInfo"\)\)/;

test("every API call carries the app version and the model", () => {
  const transfer = body(read("../components/tasks/ApiTask.brs"), "transfer");
  assert.match(transfer, sent);
  assert.match(transfer, /AddHeader\(/);
});

test("artwork carries them too, through the scene's agent", () => {
  const use = body(read("../components/common/session.brs"), "sessionUse");
  assert.match(use, sent);
  assert.match(use, /agent\.SetHeaders\(headers\)/);
});

// A stream may come from the server's plain-http home address, and carries
// its own authorization.
test("streams carry them through an agent of their own, without the token", () => {
  const agent = body(read("../components/lib/home.brs"), "homeStreamAgent");
  assert.match(agent, sent);
  assert.match(agent, /CreateObject\("roHttpAgent"\)/);
  assert.match(agent, /SetCertificatesFile\(/);
  assert.doesNotMatch(agent, /Authorization|token/i);
  assert.match(read("../components/views/PlayerView.brs"), /m\.video\.setHttpAgent\(homeStreamAgent\(\)\)/);
  assert.match(read("../components/MusicPlayer.brs"), /m\.audio\.setHttpAgent\(homeStreamAgent\(\)\)/);
});

test("the version sent is the one error reports name", () => {
  assert.match(read("../components/MainScene.brs"), /reportBody\(CreateObject\("roAppInfo"\)\.GetVersion\(\)/);
  assert.match(body(read("../components/lib/api.brs"), "apiClientHeaders"), /app\.GetVersion\(\)[\s\S]*device\.GetModelDisplayName\(\)/);
});
