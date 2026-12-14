// Check the desktop-only note (Phase 9; the owner chose desktop only for
// now): shown on touch screens (a phone, a large tablet) and in a window
// smaller than 1280 x 720, hidden at 1280 x 720 with a mouse, and closed by its button.
// The game starts in every case.
//
// usage: node tools/browser/desktop-only.mjs
//
// Needs `npm run dev` running and Node 22+. Prints a line per check and
// exits 1 if any failed.
//
// env: URL (default http://localhost:5173/), PORT (DevTools, default 9450),
//      GL, CHROME: see cdp.mjs
import { openBrowser, sleep } from "./cdp.mjs";

const url = process.env.URL || "http://localhost:5173/";
const port = Number(process.env.PORT || "9450");

// What pointing device Chrome says the machine has, so the result doesn't
// depend on the machine running this: CI's have no mouse at all, so Chrome
// there reports "can't hover" and the note (rightly) shows. Hover types:
// 1 none, 2 hover; pointer types: 1 none, 2 coarse, 4 fine.
const withMouse = ["--blink-settings=primaryHoverType=2,availableHoverTypes=2,primaryPointerType=4,availablePointerTypes=4"];
const withTouch = ["--blink-settings=primaryHoverType=1,availableHoverTypes=1,primaryPointerType=2,availablePointerTypes=2"];
let browser = null;

const look = `({
  note: getComputedStyle(document.getElementById("desktop-only")).display !== "none",
  game: Boolean(document.querySelector("main")),
})`;

async function at(width, height, touch) {
  await browser.send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: touch });
  await browser.send("Emulation.setTouchEmulationEnabled", { enabled: touch, maxTouchPoints: touch ? 5 : 1 });
  await browser.send("Emulation.setEmitTouchEventsForMouse", { enabled: touch });
  await browser.send("Page.navigate", { url });
  await sleep(2000);
  return browser.evaluate(look);
}

let failed = false;
function check(step, actual, expected) {
  const ok = JSON.stringify(actual) === JSON.stringify(expected);
  console.log(`${ok ? "ok  " : "FAIL"} ${step}${ok ? "" : `: got ${JSON.stringify(actual)}`}`);
  if (!ok) failed = true;
}

try {
  browser = await openBrowser(String(port), withMouse);
  check("a 1280 x 720 window with a mouse: no note, the game runs", await at(1280, 720, false), { note: false, game: true });
  check("a 1024 x 700 window with a mouse: the note shows, the game runs", await at(1024, 700, false), { note: true, game: true });
  await browser.close();
  browser = await openBrowser(String(port + 1), withTouch);
  check("a phone (390 x 844, touch): the note shows, the game runs", await at(390, 844, true), { note: true, game: true });
  check("a large touch screen (1366 x 1024 tablet): the note shows, the game runs", await at(1366, 1024, true), { note: true, game: true });
  await browser.evaluate(`document.getElementById("desktop-only-close").click(); true`);
  await sleep(100);
  check("Close hides the note", await browser.evaluate(look), { note: false, game: true });
} finally {
  await browser?.close();
}
process.exit(failed ? 1 : 0);
