// Play levels in parallel through the real game, for test runs, and write
// the results as JSON for analysis.
//
// usage: node tools/browser/levels.mjs [options]
//
//   --levels "A,B"   only these levels (default: every level in the armies file)
//   --shard K/N      only the Kth of N equal shares of those levels (CI spreads
//                    them over N machines; see shard.mjs)
//   --armies FILE    armies to play (default tools/browser/par-armies.json):
//                    [{ "name": "<level>", "orders": [["<Unit>", "<Lane>", count], ...],
//                       "waves": [[...orders for wave 2...], ...] }]  ("waves" only for
//                    a level with more than one wave)
//   --jobs N         levels played at once (default 4)
//   --timeout S      give up on a level after S seconds of play (default 150)
//   --out FILE       results JSON (default levels-results.json)
//   --shots DIR      save a screenshot per level into DIR (default: none)
//   --speed 1|2      play the assault at 1x or 2x speed (default 1); the
//                    simulation runs the same ticks either way, so only
//                    secondsPlayed changes
//
// Each level runs in its own headless Chrome. The page is opened at
// ?level=<name>, which the dev server's build starts at once, locked or not
// (see main.js; a production build ignores it). The army is clicked in
// through the HUD's own buttons, with the frame-time readout on, and the
// assault runs until the HUD says victory, defeat or stalled, or the timeout.
// The simulation is deterministic, so the same army gives the same outcome
// whatever the frame rate; running levels side by side only slows the clock.
//
// Before playing, the script reads the level list from the game and fails if
// a level has no army in the armies file (when --levels isn't given).
//
// Exit code: 0 if every level played was won, 1 otherwise, 2 for bad usage.
// Needs `npm run dev` running and Node 22+. env: URL (default
// http://localhost:5173/), PORT (first DevTools port, default 9400; level i
// uses PORT + i), GL, CHROME (see cdp.mjs).
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { openBrowser, rendererExpression, sleep } from "./cdp.mjs";
import { parseShard, takeShard } from "./shard.mjs";

const args = process.argv.slice(2);
const option = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
};
const known = new Set(["levels", "shard", "armies", "jobs", "timeout", "out", "shots", "speed"]);
for (let i = 0; i < args.length; i += 2) {
  if (!args[i].startsWith("--") || !known.has(args[i].slice(2)) || i + 1 >= args.length) {
    console.error(`unknown or incomplete option: ${args[i]} (see the top of tools/browser/levels.mjs)`);
    process.exit(2);
  }
}
const armiesPath = option("armies", new URL("./par-armies.json", import.meta.url).pathname);
const armies = JSON.parse(readFileSync(armiesPath, "utf8"));
const jobs = Math.max(1, Number(option("jobs", "4")));
const timeoutMs = Number(option("timeout", "150")) * 1000;
const outPath = option("out", "levels-results.json");
const shotsDir = option("shots", null);
const speed = option("speed", "1");
if (speed !== "1" && speed !== "2") {
  console.error(`--speed must be 1 or 2, not ${speed}`);
  process.exit(2);
}
const baseUrl = process.env.URL || "http://localhost:5173/";
const firstPort = Number(process.env.PORT || "9400");
const onlyLevels = option("levels", null)?.split(",").map((n) => n.trim());

const shard = option("shard", null) === null ? null : parseShard(option("shard", null));
if (option("shard", null) !== null && !shard) {
  console.error(`bad --shard: ${option("shard", null)} (expected e.g. 2/5)`);
  process.exit(2);
}

if (shotsDir) mkdirSync(shotsDir, { recursive: true });

// The HUD, as lines of text.
const hudLines = `(document.querySelector(".hud")?.innerText || "").split("\\n").map((l) => l.trim()).filter(Boolean)`;

// Read the game's own list of levels (the buttons on the level list).
async function gameLevels(port) {
  const browser = await openBrowser(port);
  try {
    await browser.send("Page.navigate", { url: baseUrl });
    for (let i = 0; i < 50; i++) {
      const names = await browser.evaluate(
        `[...document.querySelectorAll("li.level button")].map((b) => b.textContent.trim())`,
      );
      if (names.length) return names;
      await sleep(200);
    }
    throw new Error("the level list never appeared");
  } finally {
    await browser.close();
  }
}

const number = (lines, label) => {
  const line = lines.find((l) => l.startsWith(label));
  const match = line && line.slice(label.length).match(/-?\d+/);
  return match ? Number(match[0]) : null;
};

const outcomeOf = (lines) => {
  if (lines.some((l) => l.startsWith("Victory!"))) return "victory";
  if (lines.some((l) => l.startsWith("Defeat:"))) return "defeat";
  if (lines.some((l) => l.startsWith("Your units are spent"))) return "stalled";
  return null;
};

// Click orders in through the HUD, one at a time, waiting a frame after
// each click (Elm redraws on the next frame). An order whose click didn't
// change the budget was refused: too dear, or the unit's limit reached.
// Returns the refused orders.
function clickOrders(browser, orders) {
  return browser.evaluate(`(async () => {
      const nextFrame = () => new Promise((r) => requestAnimationFrame(() => setTimeout(r, 0)));
      const buttons = () => [...document.querySelectorAll("button")];
      const exact = (label) => buttons().find((b) => b.textContent.trim() === label);
      const startingWith = (prefix) => buttons().find((b) => b.textContent.trim().startsWith(prefix));
      const budget = () => Number((document.querySelector(".hud").innerText.match(/Budget: (-?\\d+)/) || [])[1]);
      const refused = [];
      for (const [unit, lane, count] of ${JSON.stringify(orders)}) {
        const unitButton = startingWith(unit + " (cost");
        if (!unitButton) { refused.push({ unit, lane, count, reason: "unit not offered" }); continue; }
        unitButton.click();
        await nextFrame();
        let missed = 0;
        for (let i = 0; i < count; i++) {
          const deploy = exact("Deploy to " + lane + " lane");
          if (!deploy) { refused.push({ unit, lane, count: count - i, reason: "no such lane" }); missed = 0; break; }
          const before = budget();
          deploy.click();
          await nextFrame();
          if (budget() === before) missed++;
        }
        if (missed) refused.push({ unit, lane, count: missed, reason: "refused (too dear or at its limit)" });
      }
      return refused;
    })()`);
}

async function playLevel(army, port) {
  const started = Date.now();
  const result = { level: army.name, orders: army.orders, outcome: "error", refusedOrders: [] };
  const browser = await openBrowser(port);
  try {
    await browser.send("Page.navigate", { url: `${baseUrl}?level=${encodeURIComponent(army.name)}` });
    let lines = [];
    for (let i = 0; i < 75 && !lines.includes(army.name); i++) {
      await sleep(200);
      lines = await browser.evaluate(hudLines);
    }
    if (!lines.includes(army.name)) throw new Error(`the page didn't open "${army.name}" (is it a built-in level, and is this the dev server?)`);
    result.budgetBefore = number(lines, "Budget:");

    result.refusedOrders = await clickOrders(browser, army.orders);
    await sleep(100);
    lines = await browser.evaluate(hudLines);
    result.budgetSpent = result.budgetBefore - number(lines, "Budget:");
    await browser.evaluate(`(() => {
      const b = [...document.querySelectorAll("button")];
      b.find((x) => x.textContent.trim() === "Show frame time (F)")?.click();
      b.find((x) => x.textContent.trim() === "Start assault")?.click();
      return true;
    })()`);
    if (speed === "2") {
      // The speed button appears once the assault has started.
      result.speedUp = await browser.evaluate(`new Promise((done) => requestAnimationFrame(() => {
        const up = [...document.querySelectorAll("button")].find((x) => x.textContent.trim() === "Speed up (2×)");
        up?.click();
        done(Boolean(up));
      }))`);
    }

    // On a level with waves, each break shows "Wave N is over ..."; click
    // in the next wave's orders (the armies file's "waves", in order; none
    // if it has no more) and start that wave.
    const laterWaves = army.waves || [];
    result.wavesPlayed = 1;
    const assaultStarted = Date.now();
    let outcome = null;
    while (!outcome && Date.now() - assaultStarted < timeoutMs) {
      await sleep(500);
      lines = await browser.evaluate(hudLines);
      outcome = outcomeOf(lines);
      if (!outcome && lines.some((l) => /^Wave \d+ is over/.test(l))) {
        const wave = result.wavesPlayed + 1;
        const refused = await clickOrders(browser, laterWaves[wave - 2] || []);
        result.refusedOrders.push(...refused.map((o) => ({ ...o, wave })));
        await browser.evaluate(`(() => {
          [...document.querySelectorAll("button")].find((x) => x.textContent.trim() === "Start wave ${wave}")?.click();
          return true;
        })()`);
        result.wavesPlayed = wave;
      }
    }
    result.outcome = outcome || "timeout";
    result.secondsPlayed = Math.round((Date.now() - assaultStarted) / 100) / 10;
    result.keepHp = number(lines, "Keep HP:");
    result.budgetLeft = number(lines, "Budget:");
    const frames = lines.find((l) => l.startsWith("Frame time:"));
    if (frames) {
      result.frameTime = {
        averageMs: Number(frames.match(/([\d.]+) ms average/)?.[1]),
        worstMs: Number(frames.match(/worst ([\d.]+) ms/)?.[1]),
      };
    }
    result.hud = lines;
    result.renderer = await browser.evaluate(rendererExpression);
    if (shotsDir) {
      result.screenshot = join(shotsDir, `${army.name.replace(/[^A-Za-z0-9]+/g, "-")}.png`);
      writeFileSync(result.screenshot, await browser.screenshot());
    }
  } catch (error) {
    result.error = String(error.message || error);
  } finally {
    await browser.close();
  }
  result.secondsTotal = Math.round((Date.now() - started) / 100) / 10;
  return result;
}

// Which levels to play.
let toPlay = armies;
if (onlyLevels) {
  const missing = onlyLevels.filter((n) => !armies.some((a) => a.name === n));
  if (missing.length) {
    console.error(`no army for: ${missing.join(", ")} (in ${armiesPath})`);
    process.exit(2);
  }
  toPlay = armies.filter((a) => onlyLevels.includes(a.name));
} else {
  const names = await gameLevels(firstPort);
  const withoutArmy = names.filter((n) => !armies.some((a) => a.name === n));
  const unknown = armies.filter((a) => !names.includes(a.name)).map((a) => a.name);
  if (withoutArmy.length || unknown.length) {
    if (withoutArmy.length) console.error(`levels with no army in ${armiesPath}: ${withoutArmy.join(", ")}`);
    if (unknown.length) console.error(`armies for levels the game doesn't have: ${unknown.join(", ")}`);
    process.exit(1);
  }
}

if (shard) toPlay = takeShard(toPlay, shard);

// Play them, `jobs` at a time.
const startedAt = new Date();
const results = new Array(toPlay.length);
let next = 0;
await Promise.all(
  Array.from({ length: Math.min(jobs, toPlay.length) }, async (_, slot) => {
    while (next < toPlay.length) {
      const i = next++;
      results[i] = await playLevel(toPlay[i], firstPort + 1 + slot);
      const r = results[i];
      console.error(`${r.outcome.padEnd(8)} ${r.level}${r.error ? ` (${r.error})` : ""}`);
    }
  }),
);

const report = {
  startedAt: startedAt.toISOString(),
  secondsTotal: Math.round((Date.now() - startedAt) / 100) / 10,
  url: baseUrl,
  jobs,
  armies: armiesPath,
  levels: results,
};
writeFileSync(outPath, JSON.stringify(report, null, 2) + "\n");

console.log(`\n${"level".padEnd(16)} ${"outcome".padEnd(8)} ${"keep".padStart(5)} ${"left".padStart(5)} ${"secs".padStart(6)} ${"avg ms".padStart(7)} refused`);
for (const r of results) {
  console.log(
    `${r.level.padEnd(16)} ${r.outcome.padEnd(8)} ${String(r.keepHp ?? "-").padStart(5)} ${String(r.budgetLeft ?? "-").padStart(5)} ${String(r.secondsPlayed ?? "-").padStart(6)} ${String(r.frameTime?.averageMs ?? "-").padStart(7)} ${r.refusedOrders.map((o) => `${o.count} ${o.unit} (${o.reason})`).join("; ")}`,
  );
}
console.log(`\n${results.filter((r) => r.outcome === "victory").length} of ${results.length} won in ${report.secondsTotal} s; results in ${outPath}`);
process.exit(results.every((r) => r.outcome === "victory") ? 0 : 1);
