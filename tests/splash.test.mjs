import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { inflateSync } from "node:zlib";

const root = new URL("..", import.meta.url).pathname;
const source = readFileSync(join(root, "components/widgets/LaunchSplash.brs"), "utf8");
const out = mkdtempSync(join(tmpdir(), "roku-images-"));
execFileSync("node", [join(root, "scripts/images.mjs"), out]);

// RGBA rows as images.mjs writes them: one IDAT, filter 0 on every row.
function decode(name) {
  const b = readFileSync(join(out, name));
  const w = b.readUInt32BE(16);
  const h = b.readUInt32BE(20);
  let at = 8;
  const idat = [];
  while (at < b.length) {
    const len = b.readUInt32BE(at);
    if (b.toString("latin1", at + 4, at + 8) === "IDAT") idat.push(b.subarray(at + 8, at + 8 + len));
    at += 12 + len;
  }
  const rows = inflateSync(Buffer.concat(idat));
  return { w, h, at: (x, y) => [...rows.subarray(y * (w * 4 + 1) + 1 + x * 4, y * (w * 4 + 1) + 5 + x * 4)] };
}

test("the in-app logo lands on the manifest splash's logo, pixel for pixel", () => {
  const placed = /uiImage\(m\.top, "logo\.png", (\d+), (\d+), (\d+), (\d+)\)/.exec(source);
  assert.ok(placed, "LaunchSplash draws logo.png");
  const [x, y, w, h] = placed.slice(1).map(Number);
  const logo = decode("logo.png");
  const splash = decode("splash_fhd.png");
  assert.deepEqual([logo.w, logo.h], [w, h], "drawn at its own size");
  const ground = splash.at(0, 0);
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      const [r, g, b, a] = logo.at(i, j);
      const over = [r, g, b].map((c, k) => ground[k] + ((c - ground[k]) * a) / 255);
      const want = splash.at(x + i, y + j);
      over.forEach((c, k) => assert.ok(Math.abs(c - want[k]) <= 1, `${i},${j}: ${over} over ground, splash ${want}`));
    }
});

test("the splash's ground is the manifest's splash color", () => {
  const manifest = readFileSync(join(root, "manifest"), "utf8");
  const color = /^splash_color=#(\w{6})$/m.exec(manifest)[1];
  const ground = decode("splash_fhd.png").at(0, 0);
  assert.equal(ground.slice(0, 3).map((c) => c.toString(16).padStart(2, "0")).join("").toUpperCase(), color);
  const ui = readFileSync(join(root, "components/common/ui.brs"), "utf8");
  assert.equal(/ground: "0x(\w{6})FF"/.exec(ui)[1], color, "uiColor's ground");
  assert.match(source, /uiColor\("ground"\)/);
});

test("the splash names only images images.mjs draws", () => {
  for (const [, name] of source.matchAll(/"([\w-]+\.png)"/g)) assert.ok(existsSync(join(out, name)), name);
});

const body = (text, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(text)?.[0] ?? "";
const scene = readFileSync(join(root, "components/MainScene.brs"), "utf8");

test("views go under the splash and take focus only once it lifts", () => {
  // The Join banner sits between them, over the views and under the splash.
  assert.match(body(scene, "init"), /m\.screens = m\.top\.CreateChild\("Group"\)\s+m\.banner = m\.top\.CreateChild\("Group"\)[^]*?m\.splash = m\.top\.CreateChild\("LaunchSplash"\)/);
  assert.match(body(scene, "push"), /m\.screens\.appendChild\(v\)\s+m\.stack\.Push\(v\)\s+bannerDraw\(\)\s+if m\.splash <> invalid then return\s+v\.setFocus\(true\)/);
  assert.match(body(scene, "drop"), /m\.screens\.removeChild\(v\)/);
  assert.match(body(scene, "onLifted"), /m\.stack\.Peek\(\)\.setFocus\(true\)/);
});

test("Home's answer hands the launch off", () => {
  const home = readFileSync(join(root, "components/views/HomeView.brs"), "utf8");
  assert.match(body(home, "onHome"), /^sub onHome\(event as object\)\s+r = event\.getData\(\)\s+(?:'.*\s+)?m\.global\.homeLoaded = true/);
  assert.match(body(scene, "onHomeLoaded"), /m\.splash\.handOff = true/);
});
