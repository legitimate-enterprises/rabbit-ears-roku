import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");
const views = readdirSync(join(root, "components/views"))
  .filter((f) => f.endsWith(".brs"))
  .map((f) => read(`components/views/${f}`));

// The server lists a collection's movies in release order.
test("the collection view keeps the movies in the order they arrive", () => {
  assert.doesNotMatch(read("components/views/CollectionView.brs"), /\.sort(by)?\(/i);
});

// Which dot a status draws is libraryMarkIcon's, in library_test.
test("collection tiles and the movie's collection buttons draw the watched dot", () => {
  assert.ok(views.some((v) => /watchStatus: libraryCollectionStatus\(/.test(v)), "a collection tile");
  assert.match(read("components/views/DetailsView.brs"), /libraryMarkIcon\(libraryCollectionStatus\(/);
});
