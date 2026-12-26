// Part of tools/check.sh (Phase 9): .github/workflows/check.yml must publish
// the game only for pushes to main, and only after every check passed. Exits
// 1 and says what is wrong if it might not. deploy-guard.test.mjs breaks
// each rule in turn.
//
// The checks run in parts, on several machines. For each of the two names
// branch protection requires, a verdict job waits for the parts and fails
// unless every one of them succeeded; the deploy waits for both verdicts.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { parts } from "./check-part.mjs";

const forMain =
  "(github.event_name == 'pull_request' && github.base_ref == 'main') || (github.event_name == 'push' && github.ref == 'refs/heads/main') || github.event_name == 'workflow_dispatch'";

// The verdict jobs, the parts each must wait for, and what each part runs.
const verdicts = {
  check: {
    name: "name: npm run check",
    if: "if: always()",
    parts: { "check-part": ["node tools/ci/check-part.mjs ${{ matrix.part }}"] },
  },
  levels: {
    name: `name: \${{ (${forMain}) && 'every level won (levels.mjs)' || 'browser checks (not run for this push)' }}`,
    if: `if: always() && (${forMain})`,
    parts: {
      "levels-part": ["node tools/browser/levels.mjs --shard ${{ matrix.shard }}/${{ strategy.job-total }} --speed 2 --jobs 2 --timeout 400 --out levels-results.json --shots level-shots"],
      "layout-part": ["node tools/browser/layout.mjs --shard ${{ matrix.shard }}/${{ strategy.job-total }} --jobs 2 --shots layout-shots"],
      "browser-part": ["node tools/browser/progress.mjs", "node tools/browser/no-webgl.mjs", "node tools/browser/touch.mjs", "node tools/browser/focus.mjs"],
    },
    partIf: `if: ${forMain}`,
  },
};

const everyPartPassed = [
  "NEEDS: ${{ toJSON(needs) }}",
  `jq -e 'length > 0 and all(.[]; .result == "success")' <<< "$NEEDS"`,
];

// The workflow's jobs: each one's own keys (indented four spaces, so a
// step's `if:` can't pass for the job's) and all its lines, trimmed.
// Comments and blank lines are left out.
function jobsOf(workflow) {
  const jobs = {};
  let job = null;
  const lines = workflow.split(/^jobs:\n/m)[1]?.split("\n") ?? [];
  for (const line of lines) {
    if (/^\s*(#.*)?$/.test(line)) continue;
    const start = /^ {2}([\w-]+):\s*$/.exec(line);
    if (start) job = jobs[start[1]] = { own: [], all: [] };
    else if (job) {
      if (/^ {4}\S/.test(line)) job.own.push(line.trim());
      job.all.push(line.trim());
    }
  }
  return jobs;
}

export function problems(workflow) {
  const jobs = jobsOf(workflow);
  const found = [];
  const mustKeep = (id, line, where = "own") => {
    if (!jobs[id]) return;
    if (!jobs[id][where].includes(line)) found.push(`the ${id} job must keep: ${line}`);
  };
  const runs = (id, command) => {
    if (jobs[id] && !jobs[id].all.some((line) => line.replace(/^(- )?run: /, "") === command)) found.push(`the ${id} job must run: ${command}`);
  };

  const expected = ["deploy", ...Object.entries(verdicts).flatMap(([id, v]) => [id, ...Object.keys(v.parts)])];
  for (const id of expected) if (!jobs[id]) found.push(`there is no ${id} job`);
  // A job this file doesn't know could fail without stopping a deploy.
  for (const id of Object.keys(jobs)) if (!expected.includes(id)) found.push(`nothing waits for the ${id} job: add it to a verdict job's needs, and to deploy-guard.mjs`);

  mustKeep("deploy", "needs: [check, levels]");
  mustKeep("deploy", "if: github.event_name == 'push' && github.ref == 'refs/heads/main'");
  for (const [id, verdict] of Object.entries(verdicts)) {
    mustKeep(id, verdict.name);
    mustKeep(id, verdict.if);
    mustKeep(id, `needs: [${Object.keys(verdict.parts).join(", ")}]`);
    for (const line of everyPartPassed) mustKeep(id, line, "all");
    for (const [part, commands] of Object.entries(verdict.parts)) {
      if (verdict.partIf) mustKeep(part, verdict.partIf);
      for (const command of commands) runs(part, command);
    }
  }

  // Every part of `npm run check`.
  mustKeep("check-part", `part: [${Object.keys(parts()).join(", ")}]`, "all");

  // Shards numbered 1, 2, 3...: one left out or repeated would leave levels
  // unchecked.
  for (const [id, job] of Object.entries(jobs)) {
    if (job.all.some((line) => /^(- )?(exclude|include|max-parallel):/.test(line))) found.push(`the ${id} job's matrix must be only its list of parts`);
    if (!job.all.some((line) => line.includes("matrix.shard"))) continue;
    const list = job.all.map((line) => /^shard: \[(.*)\]$/.exec(line)?.[1]).find(Boolean);
    const shards = list?.split(",").map(Number) ?? [];
    if (!shards.length || shards.some((n, i) => n !== i + 1)) found.push(`the ${id} job's shards must be 1, 2, 3... with none left out: [${list}]`);
  }
  if (/^\s*(- )?continue-on-error:/m.test(workflow)) found.push("continue-on-error would let a failed check pass");
  return found;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const found = problems(readFileSync(new URL("../../.github/workflows/check.yml", import.meta.url), "utf8"));
  for (const problem of found) console.error(`check.yml: ${problem}`);
  process.exit(found.length ? 1 : 0);
}
