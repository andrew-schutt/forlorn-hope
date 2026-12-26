// usage: node --test tools/ci/check-part.test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { parts, planParts, testFiles } from "./check-part.mjs";

const { check } = JSON.parse(readFileSync(new URL("../../package.json", import.meta.url), "utf8")).scripts;

test("the parts together are npm run check: every check once, every test file once", () => {
  const commands = Object.values(parts()).flat();
  const checks = check.split(" && ").map((command) => command.replace("npm run ", ""));
  assert.deepEqual([...new Set(commands.map(([name]) => name))].sort(), checks.sort());
  assert.equal(commands.filter(([name]) => name !== "check:test").length, checks.length - 1);
  const files = commands.filter(([name]) => name === "check:test").flatMap(([, ...rest]) => rest);
  assert.deepEqual(files.sort(), testFiles());
  assert.ok(files.length > 40);
});

test("a new check or test file is in some part without being listed", () => {
  const planned = JSON.stringify(planParts(`${check} && npm run check:new`, [...testFiles(), "tests/NewTest.elm"]));
  assert.match(planned, /"check:new"/);
  assert.match(planned, /"tests\/NewTest.elm"/);
});

test("what it can't split, or no longer finds, is an error", () => {
  assert.throws(() => planParts(`${check} && make lint`, testFiles()), /can't split: make lint/);
  assert.throws(() => planParts(check.replace(" && npm run check:tools", ""), testFiles()), /no longer runs check:tools/);
  assert.throws(() => planParts(check, testFiles().filter((f) => !f.includes("GameFuzz"))), /GameFuzzTest.elm is gone/);
});
