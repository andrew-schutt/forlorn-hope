// Drive the running game in headless Chrome over the DevTools protocol.
//
// usage: node tools/browser/drive.mjs <scenario.js> <waitMs> <out.png>
//
// Loads the dev server page, sets window.parArmies (from par-armies.json, for
// scenarios that play par armies), evaluates the scenario file (a JS
// expression, may be a promise), waits <waitMs>, prints the HUD text and
// saves a screenshot. Needs `npm run dev` running and Node 22+.
//
// env: URL     page to load        (default http://localhost:5173/)
//      PORT    DevTools port       (default 9334)
//      SPEED   2 sets window.speedUp = true before the scenario runs; the
//              stress scenarios then press "Speed up (2×)" once the
//              assault has started
//      WINDOW  the window's size and pixel ratio, e.g. 1440x900@2 (default:
//              Chrome's 1000x800 at 1x); stress.sh passes it through, so
//              the 200-unit check can run on a high-DPI window
//      GL, CHROME: see cdp.mjs
import { readFileSync, writeFileSync } from "node:fs";
import { openBrowser, rendererExpression, sleep } from "./cdp.mjs";

const [, , scenarioPath, waitMs, out] = process.argv;
if (!scenarioPath || !waitMs || !out) {
  console.error("usage: node tools/browser/drive.mjs <scenario.js> <waitMs> <out.png>");
  process.exit(2);
}
const scenario = readFileSync(scenarioPath, "utf8");
const parArmies = readFileSync(new URL("./par-armies.json", import.meta.url), "utf8");
const browser = await openBrowser(process.env.PORT || "9334");

try {
  if (process.env.WINDOW) {
    const match = process.env.WINDOW.match(/^(\d+)x(\d+)@([\d.]+)$/);
    if (!match) throw new Error(`WINDOW must look like 1440x900@2, not ${process.env.WINDOW}`);
    await browser.send("Emulation.setDeviceMetricsOverride", { width: Number(match[1]), height: Number(match[2]), deviceScaleFactor: Number(match[3]), mobile: false });
  }
  await browser.send("Page.navigate", { url: process.env.URL || "http://localhost:5173/" });
  await sleep(2500);
  await browser.evaluate(`window.parArmies = ${parArmies}; window.speedUp = ${process.env.SPEED === "2"}; true`);
  console.log("scenario:", await browser.evaluate(scenario));
  // Wait passively: a long-running promise inside the page can stall the
  // protocol, so scenarios should start things and return quickly.
  await sleep(Number(waitMs));
  // The HUD while a level is being played; the whole page on the list of levels.
  console.log(
    "hud:",
    await browser.evaluate(`(document.querySelector(".hud") || document.querySelector("main")).innerText.replace(/\\n/g, " | ")`),
  );
  // Scenarios that run for a while (campaign.js) keep a log of what they did.
  console.log("log:", await browser.evaluate(`(window.campaignLog || []).join(" | ")`));
  console.log("renderer:", await browser.evaluate(rendererExpression));
  writeFileSync(out, await browser.screenshot());
  console.log("screenshot:", out);
} finally {
  await browser.close();
}
