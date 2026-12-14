// Load-failure copy is written once and shown by every page that fails.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { brsValues } from "./brs-eval.mjs";

const root = new URL("..", import.meta.url).pathname;

test("a page that fails to load says so with the server's reason", () => {
  const v = brsValues({ page: 'uiLoadFailedText({ message: "Not found." })', list: 'uiListFailedText({ message: "Not found." })' }, ["components/common/ui.brs"]);
  assert.equal(v.page, "Couldn't load this: Not found.");
  assert.equal(v.list, "Couldn't load: Not found.");
});

test("the failure sentences live only in their helpers", () => {
  for (const dir of ["components/views", "components/common", "components/tasks", "components"]) {
    for (const f of readdirSync(join(root, dir)).filter((n) => n.endsWith(".brs"))) {
      const source = readFileSync(join(root, dir, f), "utf8");
      if (f === "ui.brs") continue;
      assert.doesNotMatch(source, /Couldn't load (this)?: |answer could not be read|identity couldn't be confirmed|didn't confirm its identity|"Can't reach " \+/, `${dir}/${f}`);
    }
  }
});
