// Split a list between several machines: `--shard 2/5` is the second of
// five. Every machine reads the whole list from the game itself and takes
// every fifth item, so together they cover it exactly, and a new level is
// always somebody's.

// [2, 5] from "2/5", or null if it isn't a shard.
export function parseShard(text) {
  const match = /^([1-9]\d*)\/([1-9]\d*)$/.exec(text);
  if (!match) return null;
  const [part, of] = [Number(match[1]), Number(match[2])];
  return part <= of ? [part, of] : null;
}

// This shard's items. A shard with none is an error, not a pass: it would
// report success having checked nothing.
export function takeShard(items, [part, of]) {
  const mine = items.filter((_, i) => i % of === part - 1);
  if (!mine.length) throw new Error(`shard ${part}/${of} of ${items.length} items has nothing to check`);
  return mine;
}
