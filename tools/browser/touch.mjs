// Check the game works by touch (2026-12-20; it replaces the Phase 9
// desktop-only note's check): on a phone held upright and held sideways,
// and on a large touch screen, Chrome is told it has a touch screen and no
// mouse, opens a level, and taps across the board:
// Two Roads at each size, and Crossroads and The Last Keep (crossing and
// three-way roads) on the upright phone. Each must:
//
//   1. start the game with nothing covering it (no fixed note on the page);
//   2. show a tower's description in the HUD's hover line after a tap on
//      a tower (a tap is the only way to see it on a touch screen);
//   3. order units when roads are tapped.
//
// usage: node tools/browser/touch.mjs
//
// Needs `npm run dev` running and Node 22+. Prints a line per check and
// exits 1 if any failed.
//
// env: URL (default http://localhost:5173/), PORT (DevTools, default 9450),
//      GL, CHROME: see cdp.mjs
import { openBrowser, sleep } from "./cdp.mjs";

const url = process.env.URL || "http://localhost:5173/";
const port = Number(process.env.PORT || "9450");

// Chrome is told what pointing device the machine has, so the result
// doesn't depend on the machine running this. Hover types: 1 none;
// pointer types: 2 coarse.
const withTouch = ["--blink-settings=primaryHoverType=1,availableHoverTypes=1,primaryPointerType=2,availablePointerTypes=2"];

let failed = false;
function check(step, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected);
  console.log(`${ok ? "ok  " : "FAIL"} ${step}${ok ? "" : `: got ${JSON.stringify(actual)}`}`);
  if (!ok) failed = true;
}

async function tryAt(browser, width, height, level = "Two Roads") {
  await browser.send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: true });
  await browser.send("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 5 });
  await browser.send("Page.navigate", { url: `${url}?level=${encodeURIComponent(level)}` });
  let started = false;
  for (let i = 0; i < 75 && !started; i++) {
    await sleep(200);
    started = await browser.evaluate(`Boolean(document.querySelector(".board canvas"))`);
  }
  // Anything fixed over the page (like the old desktop-only note) that
  // is showing, in the page or in the game. Not the dev server's Elm
  // debugger badge, which the debugger draws in the app's own node beside
  // main (as layout.mjs notes); a production build has none.
  const covered = await browser.evaluate(`(() => {
    const main = document.querySelector("main");
    const app = main.parentElement;
    const debuggerOwn = (e) => app !== document.body && app.contains(e) && !main.contains(e);
    return [...document.body.querySelectorAll("*")].some((e) => getComputedStyle(e).position === "fixed" && getComputedStyle(e).display !== "none" && !debuggerOwn(e));
  })()`);
  const c = await browser.evaluate(`(() => { const r = document.querySelector(".board canvas").getBoundingClientRect(); return { x: r.left, y: r.top, w: r.width, h: r.height }; })()`);
  // Tap across the board until a tap has described a tower and one has
  // ordered a unit. (A tower can come first: its top counts too.)
  let towerText = false;
  let ordered = false;
  for (let fy = 0.2; fy <= 0.85 && !(towerText && ordered); fy += 0.05) {
    for (let fx = 0.08; fx <= 0.92 && !(towerText && ordered); fx += 0.03) {
      await browser.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: c.x + fx * c.w, y: c.y + fy * c.h }] });
      await browser.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
      await sleep(60);
      towerText ||= await browser.evaluate(`/tower/i.test(document.querySelector(".hover-info")?.innerText || "")`);
      ordered ||= await browser.evaluate(`/[1-9]\\d* ordered/.test(document.querySelector(".hud")?.innerText || "")`);
    }
  }
  return { started, covered, towerText, ordered };
}

// Hold a road, send a unit there, start, and charge: all by tapping.
async function holdAndCharge(browser) {
  return tapThrough(browser, "Two Roads", ["Hold units at North", "Deploy to North lane", "Start assault", "Charge from North, 1 unit held"],
    `(document.querySelector(".hud").innerText.match(/\\d+ ordered|\\d+ on the field[^\\n]*/) || [""])[0]`);
}

// Send the sappers for the first tower, then the second, with the panel's button.
async function markATower(browser) {
  return tapThrough(browser, "Sappers' Road", [
    "Sappers attack: the first tower beside the road. Choose the next tower",
    "Sappers attack: Archer tower 1. Choose the next tower",
  ], `document.querySelector(".sapper-target button").innerText`);
}

// Tap a tower that sappers could be sent for: it is described, and the
// sappers' orders stay as they were (looking must not give orders).
async function tapATower(browser, level) {
  await browser.send("Page.navigate", { url: `${url}?level=${encodeURIComponent(level)}` });
  await sleep(2500);
  const c = await browser.evaluate(`(() => { const r = document.querySelector(".board canvas").getBoundingClientRect(); return { x: r.left, y: r.top, w: r.width, h: r.height }; })()`);
  let described = false;
  for (let fy = 0.2; fy <= 0.85 && !described; fy += 0.05) {
    for (let fx = 0.08; fx <= 0.92 && !described; fx += 0.03) {
      await browser.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: c.x + fx * c.w, y: c.y + fy * c.h }] });
      await browser.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
      await sleep(60);
      described = await browser.evaluate(`/sappers/i.test(document.querySelector(".hover-info")?.innerText || "")`);
    }
  }
  return { described, sappers: await browser.evaluate(`document.querySelector(".sapper-target button").innerText`) };
}

// Tap these buttons in turn on a level; what `read` (an expression) says after each.
async function tapThrough(browser, level, labels, read) {
  await browser.send("Page.navigate", { url: `${url}?level=${encodeURIComponent(level)}` });
  const find = (label) => `[...document.querySelectorAll(".hud button")].find((b) => b.textContent === ${JSON.stringify(label)} || b.getAttribute("aria-label") === ${JSON.stringify(label)})`;
  const said = [];
  for (const label of labels) {
    let at = null;
    for (let i = 0; i < 75 && !at; i++) {
      await sleep(200);
      at = await browser.evaluate(`(() => { const b = ${find(label)}; if (!b || b.disabled) return null; b.scrollIntoView({ block: "center" }); const r = b.getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2, tall: r.height >= 40 }; })()`);
    }
    if (!at) return [...said, `no ${label}`];
    if (!at.tall) said.push(`${label} is under 40 px tall`);
    await browser.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: at.x, y: at.y }] });
    await browser.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    await sleep(300);
    said.push(await browser.evaluate(read));
  }
  return said;
}

let browser = null;
try {
  browser = await openBrowser(String(port), withTouch);
  const works = { started: true, covered: false, towerText: true, ordered: true };
  check("a phone held upright (390 x 844): starts uncovered, a tapped tower is described, tapped roads order units", await tryAt(browser, 390, 844), works);
  check("a phone held sideways (844 x 390): the same", await tryAt(browser, 844, 390), works);
  check("a large touch screen (1366 x 1024 tablet): the same", await tryAt(browser, 1366, 1024), works);
  await browser.send("Emulation.setDeviceMetricsOverride", { width: 390, height: 844, deviceScaleFactor: 1, mobile: true });
  check("Hold and Charge by tapping", await holdAndCharge(browser), [
    "0 ordered",
    "1 ordered",
    "0 on the field, 0 waiting to enter, 1 held",
    "1 on the field, 0 waiting to enter",
  ]);
  check("marking a tower for the sappers by tapping", await markATower(browser), [
    "Archer tower 1 ▸",
    "Archer tower 2 ▸",
  ]);
  check("tapping a tower only describes it", await tapATower(browser, "Sappers' Road"), { described: true, sappers: "first tower ▸" });
  for (const level of ["Crossroads", "The Last Keep"]) {
    check(`${level} on the upright phone: the same`, await tryAt(browser, 390, 844, level), works);
  }
} finally {
  await browser?.close();
}
process.exit(failed ? 1 : 0);
