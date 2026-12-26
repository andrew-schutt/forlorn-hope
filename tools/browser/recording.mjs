// The hosted game records how it is played, unless the player opted out, and
// no other copy of it records (recording.js). Run it against a built game,
// served by anything that doesn't mind the host name:
//   npx vite build --outDir /tmp/fh --emptyOutDir
//   python3 -m http.server 5174 --directory /tmp/fh
//   node tools/browser/recording.mjs
// Chrome is told that andrew-schutt.com is this computer, and requests to the
// collector are answered here, so nothing is really sent.
import assert from "node:assert/strict";
import { openBrowser, sleep } from "./cdp.mjs";

const port = process.env.SITE_PORT || "5174";
const hosted = `http://andrew-schutt.com:${port}/`;
const collector = "https://rastro-37b523.fly.dev/";
const watch = `window.__sent = [];
  const real = window.fetch;
  window.fetch = (to, init) => {
    if (!String(to).startsWith(${JSON.stringify(collector)})) return real(to, init);
    window.__sent.push({ to: String(to), body: init.body });
    return Promise.resolve(new Response("{}", { status: 200 }));
  };`;

const browser = await openBrowser(process.env.PORT || "9481", [
  "--window-size=1280,800",
  "--host-resolver-rules=MAP andrew-schutt.com 127.0.0.1",
  // The hosted game is https, where crypto.randomUUID exists; this isn't.
  `--unsafely-treat-insecure-origin-as-secure=${hosted.slice(0, -1)}`,
]);

async function press(selector, text) {
  const at = await browser.evaluate(`(() => {
    const found = [...document.querySelectorAll(${JSON.stringify(selector)})].find((e) => e.innerText.includes(${JSON.stringify(text)}));
    if (!found) return null;
    const box = found.getBoundingClientRect();
    return [box.left + box.width / 2, box.top + box.height / 2];
  })()`);
  assert.ok(at, `"${text}" is on the page`);
  for (const type of ["mousePressed", "mouseReleased"]) {
    await browser.send("Input.dispatchMouseEvent", { type, x: at[0], y: at[1], button: "left", clickCount: 1 });
  }
}

async function play(url) {
  await browser.send("Page.navigate", { url });
  await sleep(2500);
  await press("button", "The Approach");
  await sleep(6500);
  const seen = JSON.parse(await browser.evaluate(`JSON.stringify({
    sent: window.__sent,
    started: document.querySelector(".hud") !== null,
    scripts: performance.getEntriesByType("resource").map((r) => r.name).filter((n) => n.includes("rastro")),
  })`));
  assert.ok(seen.started, `the level started at ${url}`);
  return seen;
}

function recorded({ sent }, when) {
  assert.ok(sent.length > 0, `records ${when}`);
  assert.ok(sent.every(({ to }) => /\/v1\/logs\?key=.+/.test(to)), "the key is sent");
  const bodies = sent.map(({ body }) => body).join();
  assert.ok(bodies.includes("level.started") && bodies.includes("ux.click"), "both layers are recorded");
}

function notRecorded({ sent, scripts }, when) {
  assert.deepEqual({ sent, scripts }, { sent: [], scripts: [] }, `nothing is sent or downloaded ${when}`);
}

try {
  await browser.send("Page.addScriptToEvaluateOnNewDocument", { source: watch });
  notRecorded(await play(`http://localhost:${port}/`), "on another host");
  recorded(await play(hosted), "on the hosted game");

  // Opt out the way a player does: from the list's link.
  await browser.send("Page.navigate", { url: hosted });
  await sleep(2000);
  await press("a", "What this game records");
  await sleep(1000);
  await press("button", "Turn recording off");
  assert.ok(await browser.evaluate(`document.body.innerText.includes("Recording is off in this browser.")`), "the page says so");
  notRecorded(await play(hosted), "after opting out");

  await browser.send("Page.navigate", { url: `${hosted}privacy.html` });
  await sleep(1000);
  await press("button", "Turn recording on");
  recorded(await play(hosted), "after opting back in");
  console.log("recording: ok");
} finally {
  await browser.close();
}
