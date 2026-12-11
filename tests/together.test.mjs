import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const scene = read("../components/MainScene.brs");
const player = read("../components/views/PlayerView.brs");
const details = read("../components/common/together.brs");

test("the router leaves a Watch together with the scope the player names", () => {
  assert.match(body(scene, "release"), /netCall\("leaveWatchTogether", \{ watchTogetherId: n\.leaveTogether \}, \{ scope: n\.leaveScope \}/);
  // A player the router drops, as for a deep link, leaves only this TV.
  assert.match(body(player, "close"), /n\.leaveTogether = m\.tg\.id\s+n\.leaveScope = "self"/);
  assert.match(body(player, "leave"), /^sub leave\(target as string, scope = "self" as string\)[\s\S]*n\.leaveScope = scope/);
});

// Every member's player reaches the end by itself; End for all is the only end for everyone.
test("the end of the video leaves only this TV, with no Up next", () => {
  assert.match(body(player, "onState"), /else if state = "finished" and m\.tg <> invalid\s+leave\("back"\)/);
  assert.equal(player.match(/"everyone"/g)?.length, 1);
});

test("Back asks while others watch and leaves alone otherwise", () => {
  const key = body(player, "onKeyEvent");
  assert.match(key, /else if m\.stream <> invalid and m\.tg <> invalid and togetherOthers\(m\.tg, m\.global\.profileId\)\.Count\(\) > 0\s+openMenu\("leave"\)\s+else\s+leave\("back"\)/);
  const menu = body(player, "openMenu");
  assert.match(menu, /m\.menu\.title = "Leaving the player"\s+m\.menu\.message = togetherStill\(m\.tg, m\.global\.profileId\)/);
  assert.match(menu, /\{ key: "stay", label: "Keep watching"[^}]*\}, \{ key: "leave", label: "Leave Watch Together"[^}]*\}, \{ key: "end", label: "End for all", labelTone: "bad"/);
  const chosen = body(player, "onChosen");
  assert.match(chosen, /if o\.key = "leave" then leave\("back"\)\s+if o\.key = "end" then leave\("back", "everyone"\)/);
});

test("an answer that ended it closes the player and says who ended it", () => {
  assert.match(body(player, "syncTake"), /heard = togetherOutcome\(m\.tg, w, m\.global\.profileId\)\s+if heard\.close\s+syncEnd\(heard\.notice\)/);
  assert.match(body(player, "onSync"), /else if r\.status = 404\s+syncEnd\(""\)/);
  const end = body(player, "syncEnd");
  // m.tg goes first, so close() leaves nothing for the router to leave.
  assert.match(end, /m\.tg = invalid[\s\S]*n = close\(\)[\s\S]*n\.to = "back"[\s\S]*n\.notice = said/);
  assert.match(body(scene, "onNavigate"), /if n\.notice <> invalid then say\(n\.notice\)/);
});

test("the sync chip names every other member, alone or not", () => {
  assert.match(body(player, "togetherOverlay"), /if m\.tg = invalid then return[\s\S]*uiChip\(m\.overlay, togetherSync\(m\.tg, me\)/);
  assert.doesNotMatch(player, /status = "joined"|status <> "joined"|togetherArrival/);
});

test("the banner follows the live events app-wide and stays off the player", () => {
  assert.match(read("../components/MainScene.xml"), /uri="pkg:\/components\/lib\/together\.brs"/);
  assert.match(body(scene, "tell"), /if liveNames\(events, "watch_together"\) then offersAsk\(\)/);
  assert.match(body(scene, "root"), /if name = "TabsView"\s+follow\(\)\s+offersAsk\(\)/);
  assert.match(body(scene, "onOffers"), /m\.offers = r\.data\.items/);
  for (const name of ["push", "pop"]) assert.match(body(scene, name), /bannerDraw\(\)/, name);
  const draw = body(scene, "bannerDraw");
  assert.match(draw, /subtype\(\) <> "PlayerView"[\s\S]*togetherOffer\(m\.offers, m\.global\.profileId, m\.dismissed\)/);
  assert.match(draw, /togetherBanner\(w\)/);
  assert.match(draw, /m\.screens\.translation = \[0, 0\]/);
  // Never steals focus: it only keeps or hands back focus it already had.
  for (const line of draw.split("\n").filter((l) => /setFocus/.test(l))) assert.match(line, /if focused then/);
});

test("Up from a view's top reaches Join; Down goes back", () => {
  const key = body(scene, "bannerKey");
  assert.match(key, /if key <> "up" then return false\s+m\.join\.setFocus\(true\)/);
  assert.match(key, /if key = "down" or key = "back" then m\.stack\.Peek\(\)\.setFocus\(true\)/);
  assert.match(body(scene, "onKeyEvent"), /if press and bannerKey\(key\) then return true/);
  assert.doesNotMatch(body(read("../components/views/TabsView.brs"), "onKeyEvent"), /return key = "up"/);
});

test("Join joins, then opens the title's details; Dismiss holds for this run", () => {
  assert.match(body(scene, "joinOffer"), /netCall\("joinWatchTogether", \{ watchTogetherId: m\.offer\.id \}/);
  assert.match(body(scene, "onJoinedOffer"), /if r\.ok\s+push\("details", togetherDetails\(r\.data\)\)/);
  assert.match(body(scene, "dismissOffer"), /m\.dismissed\.AddReplace\(m\.offer\.id, true\)/);
});

test("details' Leave leaves only this TV, and the lobby says how it starts", () => {
  assert.match(body(details, "togetherSelect"), /togetherAsk\("gone", "leaveWatchTogether", \{ watchTogetherId: m\.tg\.id \}, \{ scope: "self" \}\)/);
  assert.match(body(details, "togetherLobby"), /togetherHere\(m\.tg\)[\s\S]*togetherChips\(m\.tg, me\)[\s\S]*"The lobby will stay open until someone presses play\."/);
  assert.match(body(details, "togetherTake"), /togetherStarts\(was, now, m\.global\.profileId\) and m\.top\.visible/);
});

test("the player reports its status in a hold once, then on each change", () => {
  const report = body(player, "syncReport");
  assert.match(report, /if m\.gone or m\.tg = invalid or m\.tg\.hold = invalid then return/);
  assert.match(report, /togetherStatus\(m\.stream <> invalid, m\.video\.state, m\.hold, nowMs\(\), hold\.positionMs\)/);
  assert.match(report, /if hold\.id \+ status = m\.tgReported then return[\s\S]*syncAsk\("reportWatchTogetherReadiness", \{ "holdId": hold\.id, "status": status \}\)/);
  // The report is not a held poll: no round trip or floor rides on it.
  assert.match(body(player, "syncAsk"), /if op <> "reportWatchTogetherReadiness"\s+report = togetherReport/);
  assert.match(body(player, "onSync"), /if not r\.ok then m\.tgReported = ""/);
  for (const name of ["syncTake", "onState", "onStarted"]) assert.match(body(player, name), /syncReport\(\)/, name);
  // First seen in a hold: a report stands in for the first poll.
  assert.match(body(player, "syncStart"), /syncHold\(\)[\s\S]*if w\.hold <> invalid then syncReport\(\) else syncPoll\(\)/);
});

test("Play or Pause in a hold cancels it with a pause at the hold's position", () => {
  assert.match(body(player, "toggle"), /^sub toggle\(play as boolean\)[\s\S]*?if m\.tg <> invalid and m\.tg\.hold <> invalid\s+syncAsk\("setWatchTogetherState", \{ "playing": false, "positionMs": m\.tg\.hold\.positionMs \}\)\s+return/);
});

test("a jump to the shared position is reported, held to the exact frame in a hold", () => {
  const follow = body(player, "syncFollow");
  assert.match(follow, /togetherAllowance\(m\.stream, m\.tg\.hold <> invalid\)/);
  assert.match(follow, /netCall\("reportPlaybackEvent", \{ sessionId: m\.stream\.sessionId \}, \{\}, \{ "kind": "sync_jump", "positionMs": f\.seekMs, "driftMs": nowMs\(\) - f\.seekMs \}[^\n]*\n\s+seekTo\(f\.seekMs \/ 1000\)/);
  assert.match(body(player, "syncLocal"), /togetherAllowance\(m\.stream, m\.tg\.hold <> invalid\)/);
});

test("the waiting card shows after a second of hold, ticks on a start and goes at once on a cancel", () => {
  assert.match(body(player, "syncHold"), /if m\.waitHold = invalid and m\.waitCard = invalid[\s\S]*m\.waitTimer\.control = "start"/);
  assert.match(body(player, "syncHold"), /if m\.tg\.playing\s+m\.waitCard\.rows = togetherWaitRows\(m\.waitHold, true\)\s+m\.waitCard\.finish = true[\s\S]*else\s+m\.top\.removeChild\(m\.waitCard\)/);
  assert.match(body(player, "onWaitShow"), /CreateObject\("roSGNode", "WaitCard"\)[\s\S]*m\.top\.insertChild\(m\.waitCard, 2\)/);
  assert.match(player, /m\.waitTimer = timer\(1, false, "onWaitShow"\)/);
  assert.match(body(player, "onState"), /m\.loading\.visible = state = "buffering" and m\.waitCard = invalid/);
  // The card sits between the video and the overlay: the Leave menu is above it.
  assert.match(body(player, "init"), /m\.loading = [^\n]*\n[^\n]*\n[^\n]*\n\s+m\.overlay = m\.top\.CreateChild\("Group"\)/);
});

test("the waiting card draws the splash's marks", () => {
  const card = read("../components/widgets/WaitCard.brs");
  for (const image of ["disc.png", "check.png", "mark-ring.png", "mark-arc.png"]) assert.ok(card.includes(`"${image}"`), image);
  assert.match(card, /"Waiting for everyone"[\s\S]*"Playback starts when everyone is ready\."/);
});

test("a hold opens the details' player as a play does, and Play together's answer in a hold opens none twice", () => {
  assert.match(body(details, "togetherStarted"), /playing = m\.tg <> invalid and togetherActive\(m\.tg\)[\s\S]*togetherActive\(m\.tg\) then togetherOpen\(invalid\)/);
});

test("no join window or countdown is left", () => {
  const dirs = ["../components/views/", "../components/common/", "../components/lib/"];
  for (const dir of dirs) {
    for (const f of readdirSync(new URL(dir, import.meta.url))) {
      assert.doesNotMatch(read(dir + f), /\.joinMsLeft|togetherCountdown|Waiting for someone to join|\.role\b/, f);
    }
  }
});

test("a details view leaves its Watch together when the router drops it or pushes another details over it", () => {
  const helper = body(details, "togetherHeld");
  assert.match(helper, /if not togetherMine\(\) then return invalid/);
  assert.match(helper, /n = \{ leaveTogether: m\.tg\.id, leaveScope: "self" \}/);
  // An answer already in flight must not bring the Watch together back.
  assert.match(helper, /m\.tg = invalid\s+m\.tgAsk = "left"/);
  for (const view of ["DetailsView", "VideoView"]) {
    assert.match(read(`../components/views/${view}.xml`), /<function name="leaveTogether" \/>/, view);
    assert.match(body(read(`../components/views/${view}.brs`), "leaveTogether"), /return togetherHeld\(\)/, view);
  }
  assert.match(body(scene, "drop"), /leaveBehind\(v\)/);
  assert.match(body(scene, "leaveBehind"), /held = v\.callFunc\("leaveTogether"\)\s+if held <> invalid then release\(held\)/);
  // The player a details view opens follows the Watch together, so it stays.
  assert.match(body(scene, "onNavigate"), /n\.to = "details"[\s\S]*leaveBehind\(m\.stack\.Peek\(\)\)[\s\S]*push\(n\.to, n\)/);
  assert.doesNotMatch(body(scene, "onNavigate"), /n\.to = "player"[^\n]*leaveBehind/);
});
