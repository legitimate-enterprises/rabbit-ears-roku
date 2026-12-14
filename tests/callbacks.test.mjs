// SceneGraph calls an observer by name in the observing component's scope,
// and finds nothing silently when that scope lacks it; bsc does not check
// names given as strings.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, dirname, relative } from "node:path";

const root = new URL("..", import.meta.url).pathname;

function xmls(dir) {
  return readdirSync(dir).flatMap((f) => {
    const p = join(dir, f);
    if (statSync(p).isDirectory()) return xmls(p);
    return f.endsWith(".xml") ? [p] : [];
  });
}

test("every observer a component's scripts name is a function in its scope", () => {
  for (const xml of xmls(join(root, "components"))) {
    const scripts = [...readFileSync(xml, "utf8").matchAll(/<script[^>]*uri="([^"]+)"/g)].map((m) =>
      m[1].startsWith("pkg:/") ? join(root, m[1].slice(5)) : join(dirname(xml), m[1]),
    );
    const sources = scripts.map((s) => readFileSync(s, "utf8"));
    const defined = new Set(sources.flatMap((s) => [...s.matchAll(/^\s*(?:sub|function) (\w+)\(/gim)].map((m) => m[1].toLowerCase())));
    for (const [i, source] of sources.entries()) {
      for (const m of source.matchAll(/observeField(?:Scoped)?\("\w+", "(\w+)"\)/g)) {
        assert.ok(defined.has(m[1].toLowerCase()), `${relative(root, xml)}: ${relative(root, scripts[i])} observes with ${m[1]}`);
      }
    }
  }
});
