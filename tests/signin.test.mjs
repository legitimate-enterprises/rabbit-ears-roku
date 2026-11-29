import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
const body = (source, name) => new RegExp(`^(?:sub|function) ${name}\\(.*?^end (?:sub|function)`, "ms").exec(source)?.[0] ?? "";

test("the address probe asks only for health and carries no token", () => {
  const probe = body(read("../components/tasks/ApiTask.brs"), "loadProbe");
  assert.match(probe, /a\.base \+ apiRequest\("getHealth"\)\.path/);
  assert.doesNotMatch(probe, /token|Authorization|transfer\(|send\(|deliver\(/i);
});

test("finding public addresses asks only health, through the probe", () => {
  const publics = body(read("../components/tasks/ApiTask.brs"), "loadPublics");
  assert.match(publics, /loadProbe\(/);
  assert.doesNotMatch(publics, /token|Authorization|roUrlTransfer|transfer\(|send\(|deliver\(/i);
});

test("sign-in sends a credential only to a base its check chose", () => {
  const view = read("../components/views/SignInView.brs");
  assert.deepEqual([...view.matchAll(/m\.base = (?!"")/g)].length, 1, "one place chooses the base");
  assert.match(body(view, "choose"), /m\.base = base\s+m\.values\.server = serverShown\(base\)\s+sessionUse\(base, ""\)/);
  for (const name of ["signIn", "link"]) {
    const sub = body(view, name);
    const gate = sub.search(/if m\.base = ""\s+check\("\w+"\)\s+return\s+end if/);
    assert.ok(gate >= 0, `${name} checks an unchosen address first`);
    assert.ok(gate < sub.search(/netCall\(|m\.top\.navigate/), `${name} checks before it sends`);
  }
  assert.deepEqual([...view.matchAll(/netCall\("signIn"|to: "LinkView"/g)].length, 2, "and nothing else sends one");
});
