// The screenshot build keeps its own registry section, so the store
// channel's sign-in, which a sideloaded build shares, is never touched.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const sources = ["source", "components"].flatMap((d) =>
  readdirSync(join(root, d), { recursive: true })
    .filter((f) => f.endsWith(".brs"))
    .map((f) => join(d, f)),
);

test("every registry access names the section through registrySection", () => {
  for (const file of sources.filter((f) => f !== "source/registry.brs")) {
    const text = readFileSync(join(root, file), "utf8");
    for (const m of text.matchAll(/"roRegistrySection",[^\n]*/g)) assert.match(m[0], /^"roRegistrySection", registrySection\(\)\)/, file);
    for (const m of text.matchAll(/(?<![.\w])registry\.Delete\([^\n]*/g)) assert.match(m[0], /^registry\.Delete\(registrySection\(\)\)/, file);
    assert.doesNotMatch(text, /"RabbitEars/, file);
  }
});

test("the section defaults to RabbitEars and follows the manifest's registry_section", () => {
  const text = readFileSync(join(root, "source/registry.brs"), "utf8");
  assert.match(text, /GetValue\("registry_section"\)/);
  assert.match(text, /return "RabbitEars"/);
});
