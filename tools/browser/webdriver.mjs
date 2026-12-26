// Play the game in a browser other than Chrome, through WebDriver (Phase 9,
// item 8: Safari via safaridriver; Firefox via geckodriver, if installed).
// Chrome-only scripts use cdp.mjs instead.
//
// usage: node tools/browser/webdriver.mjs [--browser safari|firefox] [--shots DIR]
//
// Needs `npm run dev` running and the browser's driver listening on
// DRIVER (default http://localhost:4444): `safaridriver -p 4444` (after
// `sudo safaridriver --enable` once), or `geckodriver -p 4444`. It opens a
// real, visible browser window. It:
//   1. loads the list of levels with The Approach saved as won, and checks
//      it shows every level with The Approach won;
//   2. picks Two Roads from the list (the open level, so its win counts)
//      and plays it with its par army (par-armies.json) at
//      normal speed with the frame-time readout on, recording the readout
//      mid-assault;
//   3. waits for the victory and checks both wins are in localStorage.
// Whether the board is drawn is judged from the screenshots (--shots):
// WebGL clears its drawing buffer after each frame, so reading the
// canvas's pixels back from script shows nothing.
// Prints a line per check plus the frame-time readout, saves screenshots
// to DIR if given, and exits 1 if any check failed.
import { mkdirSync, writeFileSync, readFileSync } from "node:fs";
import { join } from "node:path";

const parArmies = JSON.parse(readFileSync(new URL("./par-armies.json", import.meta.url), "utf8"));

const args = process.argv.slice(2);
const option = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? args[i + 1] : fallback;
};
const browserName = option("browser", "safari");
const shots = option("shots", null);
const driver = process.env.DRIVER || "http://localhost:4444";
const url = process.env.URL || "http://localhost:5173/";
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function call(method, path, body) {
  const response = await fetch(`${driver}${path}`, {
    method,
    headers: { "Content-Type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const json = await response.json();
  if (!response.ok) throw new Error(`${method} ${path}: ${JSON.stringify(json.value)}`);
  return json.value;
}

const session = await call("POST", "/session", { capabilities: { alwaysMatch: { browserName } } });
const id = session.sessionId;
const run = (script) => call("POST", `/session/${id}/execute/sync`, { script, args: [] });
const go = async (address) => {
  await call("POST", `/session/${id}/url`, { url: address });
  await sleep(2000);
};
const shot = async (name) => {
  if (!shots) return;
  mkdirSync(shots, { recursive: true });
  writeFileSync(join(shots, `${browserName}-${name}.png`), Buffer.from(await call("GET", `/session/${id}/screenshot`), "base64"));
};
const click = (label) =>
  run(`const b = [...document.querySelectorAll("button")].find((x) => x.textContent.trim().startsWith(${JSON.stringify(label)})); if (b && !b.disabled) { b.click(); return true; } return false;`);

let failed = false;
function check(step, ok, detail = "") {
  console.log(`${ok ? "ok  " : "FAIL"} ${step}${detail ? `: ${detail}` : ""}`);
  if (!ok) failed = true;
}

try {
  await call("POST", `/session/${id}/window/rect`, { width: 1440, height: 900 }).catch(() => {});
  await go(url);
  await run(`localStorage.setItem("forlorn-hope.progress", JSON.stringify({ version: 1, won: ["The Approach"] })); return true;`);
  await go(url);
  const names = await run(`return [...document.querySelectorAll("li.level button")].map((b) => b.textContent.trim());`);
  const won = await run(`return [...document.querySelectorAll("li.level.won button")].map((b) => b.textContent.trim());`);
  check("the list shows every level, with the saved win", names.length === parArmies.length && JSON.stringify(won) === '["The Approach"]', `${names.length} levels, won ${JSON.stringify(won)}`);
  await shot("list");

  await click("Two Roads");
  await sleep(1000);
  // Elm redraws on the next frame, so wait after each click, as levels.mjs
  // does, and check every order landed before starting.
  const press = async (label) => {
    await click(label);
    await sleep(120);
  };
  let units = 0;
  for (const [unit, lane, count] of parArmies.find((level) => level.name === "Two Roads").orders) {
    await press(`${unit} (`);
    for (let i = 0; i < count; i++) await press(`Deploy to ${lane} lane`);
    units += count;
  }
  const ordered = await run(`return document.querySelector(".hud")?.innerText.match(/(\\d+) ordered/)?.[1] || "?";`);
  check(`the par army is ordered (${units} units)`, ordered === String(units), `${ordered} ordered`);
  await press("Show frame time (F)");
  await click("Start assault");
  await sleep(8000);
  const readout = await run(`return document.querySelector(".readout")?.textContent.trim() || "";`);
  console.log(`     frame time mid-assault: ${readout || "(no readout)"}`);
  await shot("battle");

  let saved = null;
  let resumed = 0;
  for (let i = 0; i < 90 && !saved?.includes("Two Roads"); i++) {
    await sleep(1000);
    // The game pauses when its tab is hidden (a real window can be covered
    // while this runs); carry on, and say so.
    if (await click("Resume")) resumed++;
    saved = await run(`return localStorage.getItem("forlorn-hope.progress");`);
  }
  const status = await run(`return document.querySelector(".status")?.textContent.trim() || "";`);
  if (resumed) console.log(`     the tab was hidden and the game paused ${resumed} time(s); resumed`);
  check("Two Roads is won", status.startsWith("Victory"), status);
  check("both wins are saved", JSON.stringify(JSON.parse(saved || "{}").won) === '["The Approach","Two Roads"]', saved || "nothing saved");
  await shot("victory");
} finally {
  await call("DELETE", `/session/${id}`).catch(() => {});
}
process.exit(failed ? 1 : 0);
