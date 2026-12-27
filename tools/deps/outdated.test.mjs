// Tests for outdated.mjs, with no network: run by tools/check.sh.
import assert from "node:assert/strict";
import test from "node:test";
import { bundledCommit, directPackages, newest, outdatedPackages, report, rastroChanges } from "./outdated.mjs";

test("the newest version is by number, not by letter: 1.10.0 is after 1.9.0", () => {
  assert.equal(newest(["1.9.0", "1.10.0", "1.2.0"]), "1.10.0");
});

test("direct packages come from both dependency lists; indirect ones follow them and are left out", () => {
  const elmJson = {
    dependencies: { direct: { "elm/core": "1.0.5" }, indirect: { "elm/time": "1.0.0" } },
    "test-dependencies": { direct: { "elm-explorations/test": "2.2.1" }, indirect: {} },
  };
  assert.deepEqual(directPackages("elm.json", elmJson), [
    { file: "elm.json", name: "elm/core", version: "1.0.5" },
    { file: "elm.json", name: "elm-explorations/test", version: "2.2.1" },
  ]);
});

test("only packages behind the newest release are reported", () => {
  const used = [
    { file: "elm.json", name: "elm/core", version: "1.0.5" },
    { file: "review/elm.json", name: "jfmengels/elm-review", version: "2.9.0" },
  ];
  const releases = { "elm/core": ["1.0.0", "1.0.5"], "jfmengels/elm-review": ["2.9.0", "2.16.6"] };
  assert.deepEqual(outdatedPackages(used, releases), [{ file: "review/elm.json", name: "jfmengels/elm-review", version: "2.9.0", latest: "2.16.6" }]);
});

test("the bundled commit is read from the bundle's first line, and a bundle without one is an error", () => {
  assert.equal(bundledCommit("// rastro-elm (MIT), bundled from https://github.com/andrew-schutt/rastro at 6be564f. Generated: see README.\nvar a;"), "6be564f");
  assert.throws(() => bundledCommit("var a;"), /names no commit/);
});

test("Rastro counts as changed only when the code that goes into the bundle did", () => {
  const files = ["apps/collector/src/server.ts", "packages/react/src/index.ts", "packages/elm/src/index.test.ts", "packages/elm/package.json", "packages/core/src/event.ts"];
  assert.deepEqual(rastroChanges(files), ["packages/core/src/event.ts"]);
});

test("nothing outdated reports nothing; otherwise the report names each thing and how to update it", () => {
  assert.equal(report([], []), "");
  const text = report([{ file: "review/elm.json", name: "jfmengels/elm-review", version: "2.9.0", latest: "2.16.6" }], ["packages/core/src/event.ts"]);
  for (const part of ["jfmengels/elm-review", "2.9.0", "2.16.6", "review/elm.json", "elm install", "packages/core/src/event.ts", "vendor/rastro-elm.js"]) assert.ok(text.includes(part), part);
});
