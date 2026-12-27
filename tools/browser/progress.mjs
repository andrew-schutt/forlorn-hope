// Check saved progress in the real page: main.js, the port and
// localStorage together, which elm-test can't see.
//
// usage: node tools/browser/progress.mjs
//
// Needs `npm run dev` running and Node 22+. Each step reloads the page in
// one fresh Chrome profile:
//   1. nothing stored: nothing is won;
//   2. something unreadable stored: the page still starts, nothing won;
//   3. The Approach stored as won: it shows "Won" and Two Roads is open;
//   4. winning Two Roads through the HUD (its par army in
//      par-armies.json, as the level runner) stores both names
//      and Two Roads' best result and goals, and a reload still shows them;
//   5. "Reset progress", then "Yes, forget my progress", stores nothing won,
//      and a reload shows nothing won;
//   6. a save from before the armory earns renown from its best results; an
//      upgrade chosen in the armory is stored and still chosen after a
//      reload; with every level won, the armory fits a 1280 x 720 window;
//   7. with any number of levels won, each showing its best result, the list
//      fits a 1280 x 720 window without scrolling, and no card's text is cut
//      off.
// Prints each step and exits 1 on the first that fails.
//
// env: URL (default http://localhost:5173/), PORT (DevTools, default 9420),
//      SEED (default 2026): the game's seed; GL, CHROME: see cdp.mjs; SHOT: save a picture of the full list here
import { readFileSync, writeFileSync } from "node:fs";
import { openBrowser, sleep } from "./cdp.mjs";

const parArmies = JSON.parse(readFileSync(new URL("./par-armies.json", import.meta.url), "utf8"));

const url = process.env.URL || "http://localhost:5173/";
const key = "forlorn-hope.progress";
const browser = await openBrowser(process.env.PORT || "9420");
// The page picks a random seed per visit (main.js), and Two Roads' par army
// loses on about 1 seed in 55, which once failed this check on main. So the
// page gets the seed that test levels use.
const seed = Number(process.env.SEED || 2026);
await browser.send("Page.enable");
await browser.send("Page.addScriptToEvaluateOnNewDocument", { source: `Math.random = () => ${seed} / 2 ** 31;` });

const stored = () => browser.evaluate(`localStorage.getItem(${JSON.stringify(key)})`);
const store = (value) => browser.evaluate(`localStorage.setItem(${JSON.stringify(key)}, ${JSON.stringify(value)}); true`);
const load = async () => {
  // Mark the page being left, so the wait below can't be satisfied by it.
  await browser.evaluate("window.leaving = true");
  await browser.send("Page.navigate", { url });
  for (let i = 0; i < 100; i++) {
    await sleep(100);
    const ready = await browser.evaluate(`!window.leaving && document.readyState === "complete" && document.querySelectorAll("li.level").length > 0`).catch(() => false);
    if (ready) return;
  }
  throw new Error("the list of levels didn't appear within 10 s");
};
// Each level on the list with its standing ("Won", "Next" or "Locked").
const standings = () =>
  browser.evaluate(`[...document.querySelectorAll("li.level")].map((li) => [li.querySelector("button").textContent.trim(), li.querySelector(".standing").textContent.trim()])`);
const wonNames = async () => (await standings()).filter(([, standing]) => standing === "Won").map(([name]) => name);
const click = (label) =>
  browser.evaluate(`(() => { const b = [...document.querySelectorAll("button")].find((x) => x.textContent.trim() === ${JSON.stringify(label)}); if (b && !b.disabled) { b.click(); return true; } return false; })()`);

let failed = false;
function check(step, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected);
  console.log(`${ok ? "ok  " : "FAIL"} ${step}${ok ? "" : `: got ${JSON.stringify(actual)}, wanted ${JSON.stringify(expected)}`}`);
  if (!ok) failed = true;
  return ok;
}

try {
  await load();
  await browser.evaluate("localStorage.clear(); true");
  await load();
  check("nothing stored: nothing won", await wonNames(), []);

  await store("not json {");
  await load();
  check("unreadable progress: the page starts, nothing won", [(await standings()).length > 0, await wonNames()], [true, []]);

  await store(JSON.stringify({ version: 1, won: ["The Approach"] }));
  await load();
  check("stored progress is shown", (await standings()).slice(0, 2), [["The Approach", "Won"], ["Two Roads", "Next"]]);

  await click("Two Roads");
  await sleep(300);
  for (const [unit, lane, count] of parArmies.find((level) => level.name === "Two Roads").orders) {
    await browser.evaluate(`[...document.querySelectorAll("button")].find((x) => x.textContent.trim().startsWith(${JSON.stringify(unit + " (")}))?.click(); true`);
    await sleep(100);
    for (let i = 0; i < count; i++) {
      await click(`Deploy to ${lane} lane`);
      await sleep(60);
    }
  }
  await click("Start assault");
  await sleep(500);
  await click("Speed up (2×)");
  let saved = null;
  for (let i = 0; i < 120 && !saved?.includes("Two Roads"); i++) {
    await sleep(500);
    saved = await stored();
  }
  if (!saved?.includes("Two Roads")) console.log(`     the game says: ${await browser.evaluate(`document.querySelector('[role="status"]')?.textContent`)}`);
  const { best, goals, army, ...wins } = JSON.parse(saved || "null") || {};
  check("winning Two Roads stores both names", wins, { version: 1, won: ["The Approach", "Two Roads"] });
  const result = best?.["Two Roads"];
  check("and its best result (the whole budget spent, some of 24 surviving)", [Object.keys(best || {}), result?.budgetLeft, result?.survivors > 0 && result?.survivors <= 24], [["Two Roads"], 0, true]);
  check("and the goals reached there, and an untrained army", [Object.keys(goals || {}), goals?.["Two Roads"]?.budgetLeft, typeof goals?.["Two Roads"]?.survivors, army], [["Two Roads"], false, "boolean", {}]);
  await load();
  check("a reload shows them won", await wonNames(), ["The Approach", "Two Roads"]);
  const bestLines = `[...document.querySelectorAll("li.level .best")].map((p) => p.textContent)`;
  check("and shows the best result", await browser.evaluate(bestLines), [`Best: ${result?.budgetLeft} budget left, ${result?.survivors} survived`]);

  check("reset asks first", [await click("Reset progress"), await sleep(200).then(() => click("Yes, forget my progress"))], [true, true]);
  await sleep(200);
  check("reset stores nothing won", JSON.parse((await stored()) || "null"), { version: 1, won: [], best: {}, goals: {}, army: {} });
  await load();
  check("a reload shows nothing won", await wonNames(), []);

  // A save as Phase 11 wrote it: no goals, no army. 2 levels won with results
  // far past any goal pay 6 renown; a first step costs 3.
  const rich = { budgetLeft: 9999, survivors: 999 };
  const pressed = `[...document.querySelectorAll('.choice[aria-pressed="true"] .upgrade-name')].map((e) => e.textContent)`;
  const names = parArmies.map((level) => level.name);
  await store(JSON.stringify({ version: 1, won: names.slice(0, 2), best: { [names[0]]: rich, [names[1]]: rich } }));
  await load();
  check("a save from before the armory has renown to spend", await click("Armory (6 of 6 renown left)"), true);
  await sleep(200);
  await browser.evaluate(`document.querySelector(".choice").click(); true`);
  await sleep(200);
  const chosen = await browser.evaluate(pressed);
  check("choosing an upgrade stores it", [chosen.length, Object.keys(JSON.parse(await stored()).army)], [1, ["footman"]]);
  await load();
  check("after a reload its renown is still spent", await click("Armory (3 of 6 renown left)"), true);
  await sleep(200);
  check("and it is still chosen", await browser.evaluate(pressed), chosen);

  await browser.send("Emulation.setDeviceMetricsOverride", { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
  await store(JSON.stringify({ version: 1, won: names, best: Object.fromEntries(names.map((name) => [name, rich])) }));
  await load();
  await browser.evaluate(`document.querySelector(".armory-button").click(); true`);
  await sleep(200);
  check("with every level won, the armory shows all 7 units and fits 1280 x 720", await browser.evaluate(`(() => {
    const root = document.scrollingElement;
    const cut = [...document.querySelectorAll(".unit-card, .choice")].filter((e) => e.scrollWidth > e.clientWidth + 1).length;
    return { units: document.querySelectorAll(".unit-card").length, over: Math.max(0, root.scrollHeight - innerHeight), wide: Math.max(0, root.scrollWidth - innerWidth), cut };
  })()`), { units: 7, over: 0, wide: 0, cut: 0 });

  const misfits = [];
  for (let wins = 1; wins <= names.length; wins++) {
    const won = names.slice(0, wins);
    await store(JSON.stringify({ version: 1, won, best: Object.fromEntries(won.map((name) => [name, { budgetLeft: 300, survivors: 60 }])) }));
    await load();
    const fit = await browser.evaluate(`(() => {
      const root = document.scrollingElement;
      const cut = [...document.querySelectorAll("li.level, li.level .best, li.level button")].filter((e) => e.scrollWidth > e.clientWidth + 1).length;
      return { results: ${bestLines}.length, over: Math.max(0, root.scrollHeight - innerHeight), wide: Math.max(0, root.scrollWidth - innerWidth), cut };
    })()`);
    if (fit.results !== wins || fit.over || fit.wide || fit.cut) misfits.push({ wins, ...fit });
  }
  check("with 1 to all levels won, each with its result, the list fits 1280 x 720", misfits, []);
  if (process.env.SHOT) writeFileSync(process.env.SHOT, Buffer.from((await browser.send("Page.captureScreenshot", { format: "png" })).data, "base64"));
} finally {
  await browser.close();
}
process.exit(failed ? 1 : 0);
