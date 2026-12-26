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
//      par-armies.json, as the level runner) stores both names, and a reload still shows them;
//   5. "Reset progress", then "Yes, forget my progress", stores nothing won,
//      and a reload shows nothing won.
// Prints each step and exits 1 on the first that fails.
//
// env: URL (default http://localhost:5173/), PORT (DevTools, default 9420),
//      GL, CHROME: see cdp.mjs
import { readFileSync } from "node:fs";
import { openBrowser, sleep } from "./cdp.mjs";

const parArmies = JSON.parse(readFileSync(new URL("./par-armies.json", import.meta.url), "utf8"));

const url = process.env.URL || "http://localhost:5173/";
const key = "forlorn-hope.progress";
const browser = await openBrowser(process.env.PORT || "9420");

const stored = () => browser.evaluate(`localStorage.getItem(${JSON.stringify(key)})`);
const store = (value) => browser.evaluate(`localStorage.setItem(${JSON.stringify(key)}, ${JSON.stringify(value)}); true`);
const load = async () => {
  await browser.send("Page.navigate", { url });
  await sleep(2000);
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
  check("winning Two Roads stores both names", JSON.parse(saved || "null"), { version: 1, won: ["The Approach", "Two Roads"] });
  await load();
  check("a reload shows them won", await wonNames(), ["The Approach", "Two Roads"]);

  check("reset asks first", [await click("Reset progress"), await sleep(200).then(() => click("Yes, forget my progress"))], [true, true]);
  await sleep(200);
  check("reset stores nothing won", JSON.parse((await stored()) || "null"), { version: 1, won: [] });
  await load();
  check("a reload shows nothing won", await wonNames(), []);
} finally {
  await browser.close();
}
process.exit(failed ? 1 : 0);
