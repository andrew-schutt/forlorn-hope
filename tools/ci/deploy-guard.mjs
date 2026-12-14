// Part of tools/check.sh (Phase 9): the GitHub Pages deploy in
// .github/workflows/check.yml must run only after both checks pass
// (`needs: [check, levels]`) and only for pushes to main. Exits 1 if the
// deploy job is missing or has lost either condition.
import { readFileSync } from "node:fs";

const workflow = readFileSync(new URL("../../.github/workflows/check.yml", import.meta.url), "utf8");
const afterDeploy = workflow.split(/\n {2}deploy:\n/)[1];
if (afterDeploy === undefined) {
  console.error("check.yml has no deploy job");
  process.exit(1);
}
// The job's own lines: up to the next job (a two-space-indented key).
const job = afterDeploy.split(/\n {2}[a-z-]+:\n/)[0];
const required = ["needs: [check, levels]", "if: github.event_name == 'push' && github.ref == 'refs/heads/main'"];
const missing = required.filter((line) => !job.split("\n").some((jobLine) => jobLine.trim() === line));
if (missing.length) {
  console.error(`check.yml: the deploy job must keep: ${missing.join("; ")}`);
  process.exit(1);
}
