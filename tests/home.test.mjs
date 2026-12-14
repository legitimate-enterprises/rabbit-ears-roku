// Home's model and what it says in place of rows are library_test's.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";
const view = read("../components/views/HomeView.brs");

test("Home is one getHome request with the device's date", () => {
  assert.match(body(view, "load"), /netCall\("getHome", \{ profileId: m\.global\.profileId \}, \{ date: formatToday\(\) \}/);
  for (const f of readdirSync(new URL("../components/tasks/", import.meta.url)).filter((f) => f.endsWith(".brs")))
    assert.doesNotMatch(read(`../components/tasks/${f}`), /loadHome/, f);
});

test("the hero's Details sits beside Resume and opens the entry's own page", () => {
  assert.match(body(view, "onHome"), /m\.layout = \[\["resume", "details"\]\]/);
  assert.match(body(view, "onKeyEvent"), /m\.current = "details"\s+m\.top\.navigate = libraryDetailsRoute\(m\.model\.hero\)/);
});

test("a failed getHome or Home with no row says so in place of the rows", () => {
  assert.match(body(view, "onHome"), /libraryHomeNotice\(r, m\.model\)/);
});
