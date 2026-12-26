// usage: node --test tools/browser/shard.test.mjs
import assert from "node:assert/strict";
import { test } from "node:test";
import { parseShard, takeShard } from "./shard.mjs";

test("the shards together hold every item exactly once, however many there are", () => {
  for (let count = 1; count <= 40; count++) {
    const items = Array.from({ length: count }, (_, i) => `level ${i}`);
    for (let of = 1; of <= count; of++) {
      const all = Array.from({ length: of }, (_, i) => takeShard(items, [i + 1, of])).flat();
      assert.deepEqual(all.sort(), [...items].sort(), `${count} items in ${of} shards`);
    }
  }
});

test("a shard with nothing to check is an error", () => {
  assert.throws(() => takeShard(["only level"], [2, 2]), /nothing to check/);
  assert.throws(() => takeShard([], [1, 1]), /nothing to check/);
});

test("only a part from 1 to the total is a shard", () => {
  assert.deepEqual(parseShard("2/5"), [2, 5]);
  assert.deepEqual(parseShard("5/5"), [5, 5]);
  for (const bad of ["0/5", "6/5", "5", "a/b", "1/0", "1/5x", ""]) assert.equal(parseShard(bad), null, bad);
});
