// Check keyboard focus is visible (Phase 9): pressing Tab puts focus on a
// button that shows an outline, on the list of levels and while playing.
//
// usage: node tools/browser/focus.mjs
//
// Needs `npm run dev` running and Node 22+. Prints a line per check and
// exits 1 if any failed.
//
// env: URL (default http://localhost:5173/), PORT (DevTools, default 9460),
//      GL, CHROME: see cdp.mjs
import { openBrowser, sleep } from "./cdp.mjs";

const url = process.env.URL || "http://localhost:5173/";
const browser = await openBrowser(process.env.PORT || "9460");

// What has focus, and its outline as drawn.
const focused = `(() => {
  const el = document.activeElement;
  const style = getComputedStyle(el);
  return { tag: el.tagName, text: el.textContent.trim().slice(0, 40), outline: style.outlineStyle, width: parseFloat(style.outlineWidth) };
})()`;

async function tabToButton() {
  for (let i = 0; i < 20; i++) {
    await browser.send("Input.dispatchKeyEvent", { type: "keyDown", key: "Tab", code: "Tab", windowsVirtualKeyCode: 9 });
    await browser.send("Input.dispatchKeyEvent", { type: "keyUp", key: "Tab", code: "Tab", windowsVirtualKeyCode: 9 });
    await sleep(50);
    const now = await browser.evaluate(focused);
    if (now.tag === "BUTTON") return now;
  }
  return browser.evaluate(focused);
}

let failed = false;
function check(step, state) {
  const ok = state.tag === "BUTTON" && state.outline !== "none" && state.width >= 2;
  console.log(`${ok ? "ok  " : "FAIL"} ${step}: ${JSON.stringify(state)}`);
  if (!ok) failed = true;
}

try {
  await browser.send("Emulation.setDeviceMetricsOverride", { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
  await browser.send("Page.navigate", { url });
  await sleep(2000);
  check("the list of levels: Tab reaches a button with a visible outline", await tabToButton());
  await browser.send("Page.navigate", { url: `${url}?level=Two%20Roads` });
  await sleep(2000);
  check("playing a level: Tab reaches a HUD button with a visible outline", await tabToButton());
} finally {
  await browser.close();
}
process.exit(failed ? 1 : 0);
