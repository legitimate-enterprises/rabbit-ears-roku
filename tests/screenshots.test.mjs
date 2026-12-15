// make screenshots: the script's checks before it reaches a Roku, and the
// committed store set.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const script = join(root, "scripts/screenshots.sh");
const vars = ["SCREENSHOTS_SERVER", "SCREENSHOTS_EMAIL", "SCREENSHOTS_PASSWORD", "SCREENSHOTS_GUEST_EMAIL", "SCREENSHOTS_GUEST_PASSWORD"];
const run = (env) => spawnSync("bash", [script], { encoding: "utf8", env: { PATH: process.env.PATH, HOME: process.env.HOME, ...env } });
const filled = Object.fromEntries(vars.map((v) => [v, "replace-me"]));

for (const missing of vars) {
  test(`fails naming ${missing} when it is unset`, () => {
    const r = run({ ...filled, [missing]: "" });
    assert.equal(r.status, 1, r.stderr);
    assert.match(r.stderr, new RegExp(`${missing} is not set`));
  });
}

test("skips with a message, and touches nothing, when no Roku answers", () => {
  // Nothing on a test host answers ECP on port 8060.
  const r = run({ ...filled, ROKU_HOST: "127.0.0.1", ROKU_PASSWORD: "replace-me" });
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /^skipping screenshots\/tv: no Roku answers/);
});

test("the store set is the six shots the Roku store allows, each 1920x1080", () => {
  const names = ["01-home", "03-player", "04-now-playing", "05-whos-watching", "06-stations", "07-watch-together"];
  for (const name of names) {
    const png = readFileSync(join(root, "screenshots/tv", `${name}.png`));
    assert.equal(png.toString("ascii", 12, 16), "IHDR", name);
    assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [1920, 1080], name);
  }
});
