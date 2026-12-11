// Check picking by eye: move the mouse to points on the canvas and screenshot
// each one, so you can see whether the hover highlight sits under the cursor.
//
// usage: node tools/browser/hover.mjs <outPrefix> x,y [x,y ...]
//
// Points are CSS pixels relative to the canvas's top-left corner. Writes
// <outPrefix>-0.png, <outPrefix>-1.png, ... and prints the hovered state.
//
// It also checks that the board stays put: after each move it measures the
// canvas again, and exits 1 if it moved (Phase 6: a hover line that only
// appeared while hovering pushed the board down under the cursor). Hover a
// tower and then empty ground to test that, e.g. on The Lookout:
//   URL="http://localhost:5173/?level=The%20Lookout" node tools/browser/hover.mjs h 390,250 200,100
// Needs `npm run dev` running. Same env vars as drive.mjs (URL, GL, CHROME,
// PORT; default port 9333).
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [, , out, ...points] = process.argv;
if (!out || !points.length) {
  console.error("usage: node tools/browser/hover.mjs <outPrefix> x,y [x,y ...]");
  process.exit(2);
}
const port = process.env.PORT || "9333";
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

  await send("Page.enable");
  await send("Page.navigate", { url: process.env.URL || "http://localhost:5173/" });
  await sleep(3000);
  const canvasRect = async () =>
    JSON.parse(
      (
        await send("Runtime.evaluate", {
          expression: "JSON.stringify(document.querySelector('canvas').getBoundingClientRect())",
          returnByValue: true,
        })
      ).result.value,
    );
  const rect = await canvasRect();
  console.log("canvas at", rect.x, rect.y, "size", rect.width, "x", rect.height);
  let moved = false;
  let n = 0;
  for (const p of points) {
    const [x, y] = p.split(",").map(Number);
    await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: rect.x + x, y: rect.y + y });
    await sleep(400);
    const shot = await send("Page.captureScreenshot", { format: "png" });
    const file = `${out}-${n++}.png`;
    writeFileSync(file, Buffer.from(shot.data, "base64"));
    const now = await canvasRect();
    const hud = (
      await send("Runtime.evaluate", { expression: "document.querySelector('.hover-info')?.textContent || ''", returnByValue: true })
    ).result.value;
    console.log(`${x},${y} ->`, file, hud ? `(hover: ${hud})` : "(nothing described)");
    if (now.x !== rect.x || now.y !== rect.y) {
      console.log(`  the board moved: canvas now at ${now.x} ${now.y}`);
      moved = true;
    }
  }
  ws.close();
  if (moved) process.exitCode = 1;
} finally {
  chrome.kill();
  await sleep(300);
  rmSync(profile, { recursive: true, force: true });
}
