import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const root = new URL("..", import.meta.url).pathname;
const read = (f) => readFileSync(join(root, f), "utf8");

// The server lists a collection's movies in release order.
test("the collection view keeps the movies in the order they arrive", () => {
  assert.doesNotMatch(read("components/views/CollectionView.brs"), /\.sort(by)?\(/i);
});

test("collection tiles and the movie's collection buttons draw the watched dot", () => {
  assert.match(read("components/views/GridView.brs"), /watchStatus: libraryCollectionStatus\(x\)/);
  assert.match(read("components/views/DetailsView.brs"), /libraryCollectionStatus\(item\.collections\[i\]\)/);
});
