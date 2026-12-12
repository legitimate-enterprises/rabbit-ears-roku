import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const view = read("../components/views/HomeView.brs");

test("Home is one getHomeV3 request with the device's date", () => {
  assert.match(body(view, "load"), /netCall\("getHomeV3", \{ profileId: m\.global\.profileId \}, \{ date: formatToday\(\) \}/);
  assert.doesNotMatch(read("../components/tasks/ApiTask.brs"), /loadHome/);
});

test("the hero's Details sits beside Resume and opens the entry's own page", () => {
  assert.match(body(view, "onHome"), /m\.layout = \[\["resume", "details"\]\]/);
  assert.match(body(view, "onKeyEvent"), /m\.current = "details"\s+m\.top\.navigate = libraryDetailsRoute\(m\.model\.hero\)/);
});

test("a failed getHomeV3 shows the load error, and Home with no row says so", () => {
  const drawn = body(view, "onHome");
  assert.match(drawn, /if not r\.ok\s+uiLabel\(m\.top, "Couldn't load Home: " \+ r\.message[\s\S]*?return\s+end if\s+m\.model = libraryHome\(r\.data\)\s+if libraryHomeEmpty\(m\.model\)\s+uiLabel\(m\.top, "Nothing here yet\."/);
});
