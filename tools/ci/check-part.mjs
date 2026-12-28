// Run one part of `npm run check` on its own machine (CI only; use
// `npm run check` itself locally). The parts are worked out from package.json
// and the test files, so together they are always exactly `npm run check`:
// a new check or test file goes into "rest" until it is given a part here.
//
// usage: node tools/ci/check-part.mjs <part>
import { spawnSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../../", import.meta.url));

// The test files slow enough for a machine each (most of elm-test's time is
// in these four, 2026-12-28).
const slowTests = {
  "par-armies": "tests/Game/ParArmyTest.elm",
  "game-fuzz": "tests/GameFuzzTest.elm",
  "all-levels-fuzz": "tests/Game/AllLevelsFuzzTest.elm",
  spam: "tests/Game/SpamTest.elm",
};
// check:tools copies files into tests/, so it can't share a folder with
// elm-test; the balance report also keeps every core busy.
const slowChecks = { tools: "check:tools" };

// Each part's `npm run` commands, from the `check` script and the list of
// test files. Throws if it can't account for everything.
export function planParts(checkScript, testFiles) {
  const checks = checkScript.split("&&").map((command) => {
    const name = /^\s*npm run (check:[\w-]+)\s*$/.exec(command)?.[1];
    if (!name) throw new Error(`"check" in package.json has a step this script can't split: ${command.trim()}`);
    return name;
  });
  for (const check of ["check:test", ...Object.values(slowChecks)]) {
    if (!checks.includes(check)) throw new Error(`"check" in package.json no longer runs ${check}`);
  }
  for (const file of Object.values(slowTests)) {
    if (!testFiles.includes(file)) throw new Error(`${file} is gone; update tools/ci/check-part.mjs`);
  }
  const otherTests = testFiles.filter((file) => !Object.values(slowTests).includes(file));
  const parts = {};
  for (const [part, file] of Object.entries(slowTests)) parts[part] = [["check:test", file]];
  for (const [part, check] of Object.entries(slowChecks)) parts[part] = [[check]];
  parts.rest = checks
    .filter((check) => !Object.values(slowChecks).includes(check))
    .map((check) => (check === "check:test" ? [check, ...otherTests] : [check]));
  return parts;
}

// Every .elm file under tests/, as elm-test finds them when given none.
export function testFiles() {
  return readdirSync(`${root}tests`, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && entry.name.endsWith(".elm"))
    .map((entry) => `${entry.parentPath}/${entry.name}`.slice(root.length))
    .sort();
}

export const parts = () => planParts(JSON.parse(readFileSync(`${root}package.json`, "utf8")).scripts.check, testFiles());

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const all = parts();
  const commands = Object.hasOwn(all, process.argv[2] ?? "") ? all[process.argv[2]] : null;
  if (!commands) {
    console.error(`usage: node tools/ci/check-part.mjs ${Object.keys(all).join("|")}`);
    process.exit(2);
  }
  for (const [check, ...files] of commands) {
    const { status } = spawnSync("npm", ["run", check, ...(files.length ? ["--", ...files] : [])], { cwd: root, stdio: "inherit" });
    if (status !== 0) process.exit(status || 1);
  }
}
