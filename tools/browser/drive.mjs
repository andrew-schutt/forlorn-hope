// Drive the running game in headless Chrome over the DevTools protocol.
//
// usage: node tools/browser/drive.mjs <scenario.js> <waitMs> <out.png>
//
// Loads the dev server page, evaluates the scenario file (a JS expression,
// may be a promise), waits <waitMs>, prints the HUD text and saves a
// screenshot. Needs `npm run dev` running and Node 22+ (built-in WebSocket).
//
// env: URL     page to load        (default http://localhost:5173/)
//      GL      Chrome GL flag      (default --use-angle=swiftshader, software;
//                                   --use-angle=metal uses the GPU on macOS)
//      CHROME  Chrome binary       (default: the macOS app path)
//      PORT    DevTools port       (default 9334)
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [, , scenarioPath, waitMs, out] = process.argv;
if (!scenarioPath || !waitMs || !out) {
  console.error("usage: node tools/browser/drive.mjs <scenario.js> <waitMs> <out.png>");
  process.exit(2);
}
const scenario = readFileSync(scenarioPath, "utf8");
const port = process.env.PORT || "9334";
const profile = mkdtempSync(join(tmpdir(), "forlorn-hope-chrome-"));
const chrome = spawn(
  process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  [
    "--headless=new",
    process.env.GL || "--use-angle=swiftshader",
    "--enable-unsafe-swiftshader",
    "--hide-scrollbars",
    "--window-size=1000,800",
    `--remote-debugging-port=${port}`,
    `--user-data-dir=${profile}`,
    "about:blank",
  ],
  { stdio: "ignore" },
);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

try {
  let targets = [];
  for (let i = 0; i < 50 && !targets.length; i++) {
    try {
      targets = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
    } catch {}
    if (!targets.length) await sleep(200);
  }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0;
  const pending = new Map();
  ws.onmessage = (e) => {
    const m = JSON.parse(e.data);
    if (pending.has(m.id)) {
      pending.get(m.id)(m.result);
      pending.delete(m.id);
    }
  };
  const send = (method, params = {}) =>
    new Promise((r) => {
      const i = ++id;
      pending.set(i, r);
      ws.send(JSON.stringify({ id: i, method, params }));
    });
  const evaluate = async (expression) => {
    const res = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
    if (res.exceptionDetails) throw new Error(JSON.stringify(res.exceptionDetails));
    return res.result.value;
  };

  await send("Page.enable");
  await send("Page.navigate", { url: process.env.URL || "http://localhost:5173/" });
  await sleep(2500);
  console.log("scenario:", await evaluate(scenario));
  // Wait passively: a long-running promise inside the page can stall the
  // protocol, so scenarios should start things and return quickly.
  await sleep(Number(waitMs));
  // The HUD while a level is being played; the whole page on the list of levels.
  console.log(
    "hud:",
    await evaluate(`(document.querySelector(".hud") || document.querySelector("main")).innerText.replace(/\\n/g, " | ")`),
  );
  // Scenarios that run for a while (campaign.js) keep a log of what they did.
  console.log("log:", await evaluate(`(window.campaignLog || []).join(" | ")`));
  console.log(
    "renderer:",
    await evaluate(`(() => {
      const gl = document.createElement("canvas").getContext("webgl");
      const d = gl && gl.getExtension("WEBGL_debug_renderer_info");
      return d ? gl.getParameter(d.UNMASKED_RENDERER_WEBGL) : "unknown";
    })()`),
  );
  const shot = await send("Page.captureScreenshot", { format: "png" });
  writeFileSync(out, Buffer.from(shot.data, "base64"));
  console.log("screenshot:", out);
  ws.close();
} finally {
  chrome.kill();
  await sleep(300);
  rmSync(profile, { recursive: true, force: true });
}
