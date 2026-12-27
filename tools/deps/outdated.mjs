// Lists what is outdated among the dependencies Dependabot can't check here:
// the Elm packages (its Elm support runs the 0.19.0 compiler, which refuses
// this project's elm.json) and vendor/rastro-elm.js, a bundled copy. npm
// packages and GitHub Actions are Dependabot's (.github/dependabot.yml).
//
// usage: node tools/deps/outdated.mjs
//
// Prints a report in Markdown and exits 1 if anything is outdated; prints
// one line and exits 0 if nothing is; exits 2 if it couldn't check, so that
// a network failure never reads as "all current". The weekly workflow
// .github/workflows/outdated.yml turns the report into an issue.
//
// env: GITHUB_TOKEN (optional): raises GitHub's limit on requests
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const root = new URL("../../", import.meta.url);
const read = (path) => readFileSync(new URL(path, root), "utf8");

const byNumber = (a, b) => {
  const [x, y] = [a, b].map((version) => version.split(".").map(Number));
  return x[0] - y[0] || x[1] - y[1] || x[2] - y[2];
};

export const newest = (versions) => [...versions].sort(byNumber).at(-1);

// Only direct packages: `elm install` picks the indirect ones to suit them.
export const directPackages = (file, elmJson) =>
  [elmJson.dependencies, elmJson["test-dependencies"]].flatMap(({ direct }) => Object.entries(direct).map(([name, version]) => ({ file, name, version })));

export const outdatedPackages = (used, releases) =>
  used.map((one) => ({ ...one, latest: newest(releases[one.name]) })).filter(({ version, latest }) => version !== latest);

export function bundledCommit(bundle) {
  const commit = bundle.split("\n")[0].match(/ at ([0-9a-f]{7,40})\b/)?.[1];
  if (!commit) throw new Error("the first line of vendor/rastro-elm.js names no commit");
  return commit;
}

// rastro-elm is built from these three packages; the rest of Rastro (its
// collector, dashboard and other libraries) never reaches the bundle.
export const rastroChanges = (files) => files.filter((file) => /^packages\/(elm|browser|core)\/src\//.test(file) && !/\.test\.\w+$/.test(file));

export function report(packages, rastro) {
  const parts = [];
  if (packages.length > 0) {
    parts.push(
      "## Elm packages",
      ["| Package | Used | Latest | In |", "| --- | --- | --- | --- |", ...packages.map((one) => `| [${one.name}](https://package.elm-lang.org/packages/${one.name}/latest/) | ${one.version} | ${one.latest} | \`${one.file}\` |`)].join("\n"),
      "Update with `elm install <package>` (in `review/` for `review/elm.json`; `npx elm-test install` for test packages), never by editing the file. Then run `npm run check`.",
    );
  }
  if (rastro.length > 0) {
    parts.push("## Bundled Rastro", ["The code in `vendor/rastro-elm.js` has changed since it was bundled:", "", ...rastro.map((file) => `- \`${file}\``)].join("\n"), 'To renew it, see README, "Recording the hosted game".');
  }
  return parts.join("\n\n");
}

async function getJson(url, headers = {}) {
  const response = await fetch(url, { headers, signal: AbortSignal.timeout(20000) });
  if (!response.ok) throw new Error(`${url} answered ${response.status}`);
  return response.json();
}

async function main() {
  const used = ["elm.json", "review/elm.json"].flatMap((file) => directPackages(file, JSON.parse(read(file))));
  const names = [...new Set(used.map(({ name }) => name))];
  const token = process.env.GITHUB_TOKEN;
  const compare = `https://api.github.com/repos/andrew-schutt/rastro/compare/${bundledCommit(read("vendor/rastro-elm.js"))}...main`;
  const [releases, rastro] = await Promise.all([
    Promise.all(names.map(async (name) => [name, Object.keys(await getJson(`https://package.elm-lang.org/packages/${name}/releases.json`))])),
    getJson(compare, token ? { authorization: `Bearer ${token}` } : {}),
  ]);
  // GitHub lists at most 300 files; more than that could hide a change.
  if (rastro.files.length >= 300) throw new Error("too many files changed in Rastro to list; look by hand");
  const text = report(outdatedPackages(used, Object.fromEntries(releases)), rastroChanges(rastro.files.map(({ filename }) => filename)));
  console.log(text || `All ${names.length} direct Elm packages and the bundled Rastro are current.`);
  return text ? 1 : 0;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  process.exitCode = await main().catch((error) => {
    console.error(`Couldn't check: ${error.message}${error.cause ? ` (${error.cause.message})` : ""}`);
    return 2;
  });
}
