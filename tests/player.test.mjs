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
