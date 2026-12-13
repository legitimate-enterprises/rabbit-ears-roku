import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const view = read("../components/views/TroubleshootingView.brs");

test("Troubleshooting in Preferences opens its view", () => {
  assert.match(body(read("../components/views/PreferencesView.brs"), "enter"), /"Troubleshooting"[\s\S]*?m\.top\.navigate = \{ to: "details", view: "TroubleshootingView" \}/);
});

test("the scene keeps each error it reports, and a sign-out forgets them", () => {
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "onClientError"), /m\.global\.recentErrors = troubleKeep\(m\.global\.recentErrors, e, at\)/);
  assert.match(body(read("../components/common/session.brs"), "sessionReset"), /m\.global\.recentErrors = \[\]/);
});

test("Send to server log sends the page through reportClientErrors", () => {
  const send = body(view, "send");
  assert.match(send, /reportBody\([^\n]*troubleReport\(text\)/);
  assert.match(send, /netCall\("reportClientErrors"/);
});

test("a danger drops the queued writes before it clears or signs out", () => {
  const confirmed = body(view, "onConfirmed");
  assert.match(confirmed, /m\.global\.queue\.command = \{ op: "drop" \}[\s\S]*if m\.danger = "reset" then reset\(\) else clearCache\(\)/);
});

test("Reset tells the server only while it answers, and forgets the device either way", () => {
  assert.match(body(view, "reset"), /if m\.online = true[\s\S]*netCall\("signOut"[\s\S]*else[\s\S]*onResetSignedOut\(\)/);
  assert.match(body(view, "onResetSignedOut"), /sessionReset\(\)[\s\S]*navigate = \{ to: "SignInView" \}/);
  const reset = body(read("../components/common/session.brs"), "sessionReset");
  assert.match(reset, /registry\.Delete\(registrySection\(\)\)/);
  assert.match(reset, /DeleteFile\(trustFile\(\)\)/);
});

test("Clear cached data keeps the sign-in and reads Me and Home again", () => {
  const clear = body(view, "clearCache");
  assert.match(clear, /cacheClear\("cachefs:\/"\)[\s\S]*cacheClear\(artDir\(\)\)[\s\S]*sectionsForget\(\)[\s\S]*netCall\("getMe"/);
  assert.doesNotMatch(clear, /sessionClear|signOut/);
  assert.match(body(view, "onMe"), /m\.global\.me = r\.data[\s\S]*navigate = \{ to: "TabsView" \}/);
});
