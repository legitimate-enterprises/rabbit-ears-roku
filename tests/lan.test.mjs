// The wiring of a server trusted by its certificate: where the token may
// go, what triggers rediscovery, and how artwork and media reach it.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const brs = (dir) => readdirSync(new URL(dir, import.meta.url)).filter((f) => f.endsWith(".brs")).map((f) => [dir + f, read(dir + f)]);

test("every token-carrying transfer is set up for the server's mode, and none on first use carries the token", () => {
  for (const [file, name] of [["../components/tasks/ApiTask.brs", "transfer"], ["../components/tasks/ArtTask.brs", "artFetch"]]) {
    const sub = body(read(file), name);
    assert.match(sub, /trustSetup\(xfer, m\.global\.trust\)/, file);
    assert.doesNotMatch(sub, /ca-bundle/, file);
    assert.match(sub, /if m\.global\.token <> "" and m\.global\.trust <> "first" then headers\["Authorization"\]/, file);
  }
});

test("a lost server is looked for before the request answers, and asked again only where it was found", () => {
  const deliver = body(read("../components/tasks/ApiTask.brs"), "deliver");
  const lost = deliver.search(/if lost = "lost" and m\.global\.serverCert <> "" and m\.global\.token <> "" and rediscover\(since\) then reply = attempt\(req\)/);
  assert.ok(lost > 0, "rediscovery on a trigger");
  assert.ok(lost < deliver.search(/return reply/), "before the answer, so before the queue says offline");
  assert.match(deliver, /since = m\.global\.rediscovered\.gen\s+reply = attempt\(req\)/, "since is taken before the request");
  const scene = read("../components/MainScene.brs");
  assert.match(body(scene, "onRediscover"), /if not trustRuns\(event\.getData\(\)\.since, m\.global\.rediscovered\.gen, m\.finding\) then return\s+m\.finding = true/);
  assert.match(body(scene, "onFound"), /m\.finding = false/);
});

test("the certificate file is written from the registry before the scene sends anything", () => {
  const main = read("../source/main.brs");
  assert.ok(main.search(/WriteAsciiFile\("tmp:\/server\.pem", cert\)/) < main.search(/CreateScene/));
  assert.match(read("../components/lib/trust.brs"), /function trustFile\(\) as string\s+return "tmp:\/server\.pem"/);
});

test("server artwork goes through uiServerImage, never straight to a Poster", () => {
  assert.match(body(read("../components/common/ui.brs"), "uiArtPoster"), /uiServerImage\(p, url\)/);
  for (const [file, text] of [...brs("../components/views/"), ...brs("../components/widgets/"), ...brs("../components/common/")]) {
    assert.doesNotMatch(text, /\.uri = (m\.global\.server|uiArtUrl|uiServerArt|uiPersonArtUrl)/, file);
  }
});

test("media and subtitles are reached through the media base, never the token-carrying one", () => {
  for (const file of ["../components/views/PlayerView.brs", "../components/MusicPlayer.brs"]) {
    const text = read(file);
    assert.doesNotMatch(text, /m\.global\.server \+ (stream\.streamUrl|s\.url|c\.url)/, file);
    assert.doesNotMatch(text, /homeStreamBase\(m\.global\.server, m\.global\.home\)/, file);
  }
});

test("sign-in on first use keeps nothing until the server's key checks out", () => {
  const session = read("../components/common/session.brs");
  const signedIn = body(session, "sessionSignedIn");
  assert.ok(signedIn.search(/netLoad\("trust"/) < signedIn.search(/sessionSave/));
  assert.match(signedIn, /if m\.global\.trust = "first" then return "refused"\s+sessionKeep/);
  assert.match(body(session, "sessionTrusted"), /if m\.global\.trust = "first" then return false/);
  const trust = body(read("../components/tasks/ApiTask.brs"), "loadTrust");
  assert.match(trust, /loadProbe\(\{ base: a\.base, trust: "pin" \}\)\s+if trustSame\(r, a\.key\.serverId\)/);
});
