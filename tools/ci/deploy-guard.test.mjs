// Breaks each rule deploy-guard.mjs keeps, one at a time, in a copy of the
// real workflow, and checks the guard notices.
// usage: node --test tools/ci/deploy-guard.test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { problems } from "./deploy-guard.mjs";

const workflow = readFileSync(new URL("../../.github/workflows/check.yml", import.meta.url), "utf8");

// The text of one job, from its key to the next job's.
const jobText = (id) => {
  const text = new RegExp(`^  ${id}:\\n(?:(?!  [\\w-]+:\\n).*\\n)*`, "m").exec(workflow)?.[0];
  assert.ok(text, `no ${id} job`);
  return text;
};
const inJob = (id, from, to) => {
  const job = jobText(id);
  assert.ok(job.includes(from), `${id} has no: ${from}`);
  return workflow.replace(job, () => job.replace(from, () => to));
};
const noticed = (changed, expected) => {
  assert.notEqual(changed, workflow);
  assert.match(problems(changed).join("\n"), expected);
};

test("the workflow as it is passes", () => assert.deepEqual(problems(workflow), []));

test("the deploy waits for both verdicts, on pushes to main only", () => {
  noticed(inJob("deploy", "needs: [check, levels]", "needs: [check]"), /deploy job must keep: needs/);
  noticed(inJob("deploy", "needs: [check, levels]", "needs: [levels]"), /deploy job must keep: needs/);
  noticed(inJob("deploy", "    if: github.event_name == 'push' && github.ref == 'refs/heads/main'\n", ""), /deploy job must keep: if/);
  noticed(inJob("deploy", "if: github", "if: always() && github"), /deploy job must keep: if/);
  noticed(workflow.replace(jobText("deploy"), ""), /no deploy job/);
});

test("a condition moved from a job to one of its steps doesn't count", () => {
  const line = "    if: github.event_name == 'push' && github.ref == 'refs/heads/main'\n";
  noticed(inJob("deploy", line, "").replace("      - run: npx vite build", `      - if: ${line.trim().slice(4)}\n        run: npx vite build`), /deploy job must keep: if/);
});

for (const [verdict, parts] of Object.entries({ check: ["check-part"], levels: ["levels-part", "layout-part", "browser-part"] })) {
  test(`${verdict} waits for every one of its parts`, () => {
    const needs = /needs: \[(.*)\]/.exec(jobText(verdict))[1];
    assert.equal(needs, parts.join(", "));
    for (const part of parts) {
      const fewer = parts.filter((p) => p !== part).join(", ");
      noticed(inJob(verdict, `[${needs}]`, `[${fewer}]`), /must keep: needs/);
      noticed(workflow.replace(jobText(part), ""), new RegExp(`no ${part} job`));
    }
  });

  test(`${verdict} runs whatever happened to its parts, and fails unless all succeeded`, () => {
    noticed(inJob(verdict, "if: always()", "if: success()"), /must keep: if/);
    noticed(inJob(verdict, '.result == "success"', '.result != "failure"'), /must keep: jq/);
    noticed(inJob(verdict, "jq -e", "jq"), /must keep: jq/);
  });
}

test("the required names stay, and a push that skips the browser checks doesn't use theirs", () => {
  noticed(inJob("check", "name: npm run check", "name: checks"), /check job must keep: name/);
  noticed(workflow.replace(/^    name: \$\{\{.*every level won.*$/m, "    name: every level won (levels.mjs)"), /levels job must keep: name/);
});

test("every check still runs", () => {
  for (const script of ["progress", "no-webgl", "touch", "focus"]) {
    noticed(inJob("browser-part", `run: node tools/browser/${script}.mjs`, "run: true"), new RegExp(`must run: .*${script}`));
  }
  noticed(inJob("levels-part", "levels.mjs --shard", "levels.mjs --levels Crossroads --shard"), /must run: .*levels/);
  noticed(inJob("layout-part", "layout.mjs --shard", "layout.mjs --sizes 1280x720@1 --shard"), /must run: .*layout/);
  noticed(workflow.replace("      - name: Every part passed", "      - continue-on-error: true\n        name: Every part passed"), /continue-on-error/);
});

test("every part of npm run check is listed", () => {
  for (const part of ["par-armies, ", "game-fuzz, ", "all-levels-fuzz, ", "tools, ", ", rest"]) {
    noticed(inJob("check-part", part, ""), /check-part job must keep: part/);
  }
  noticed(inJob("check-part", "run: node tools/ci/check-part.mjs ${{ matrix.part }}", "run: true"), /check-part job must run/);
  noticed(inJob("check-part", "      matrix:\n", "      matrix:\n        exclude: [{ part: tools }]\n"), /only its list/);
});

test("no shard is left out or repeated", () => {
  for (const part of ["levels-part", "layout-part"]) {
    noticed(inJob(part, "shard: [1, 2, ", "shard: [1, "), /none left out/);
    noticed(inJob(part, "shard: [1, 2, ", "shard: [1, 1, "), /none left out/);
    noticed(inJob(part, "      matrix:\n", "      matrix:\n        exclude: [{ shard: 2 }]\n"), /only its list/);
  }
});

test("a new job must be waited for", () => {
  noticed(`${workflow}\n  extra:\n    runs-on: ubuntu-latest\n    steps:\n      - run: "false"\n`, /nothing waits for the extra job/);
});
