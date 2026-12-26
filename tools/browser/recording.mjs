// The hosted game records only from the owner's private link (recording.js).
// Run it against a built game, since that is what is hosted:
//   npx vite build --outDir /tmp/fh --emptyOutDir
//   npx vite preview --outDir /tmp/fh --port 5174 --strictPort
//   URL=http://localhost:5174/ node tools/browser/recording.mjs
// Requests to the collector are answered here, so nothing is really sent.
import assert from "node:assert/strict";
import { openBrowser, sleep } from "./cdp.mjs";

const url = process.env.URL || "http://localhost:5174/";
const collector = "https://rastro-37b523.fly.dev/";
const watch = `window.__sent = [];
  const real = window.fetch;
  window.fetch = (to, init) => {
    if (!String(to).startsWith(${JSON.stringify(collector)})) return real(to, init);
    window.__sent.push({ to: String(to), body: init.body });
    return Promise.resolve(new Response("{}", { status: 200 }));
  };`;

const browser = await openBrowser(process.env.PORT || "9481", ["--window-size=1280,800"]);
try {
  await browser.send("Page.addScriptToEvaluateOnNewDocument", { source: watch });

  async function play(hash) {
    // A blank page between, or a change of hash alone would not reload.
    await browser.send("Page.navigate", { url: "about:blank" });
    await sleep(300);
    await browser.send("Page.navigate", { url: url + hash });
    await sleep(2500);
    const at = await browser.evaluate(`(() => {
      const button = [...document.querySelectorAll("button")].find((b) => b.innerText.includes("The Approach"));
      const box = button.getBoundingClientRect();
      return [box.left + box.width / 2, box.top + box.height / 2];
    })()`);
    for (const type of ["mousePressed", "mouseReleased"]) {
      await browser.send("Input.dispatchMouseEvent", { type, x: at[0], y: at[1], button: "left", clickCount: 1 });
    }
    await sleep(7000);
    return JSON.parse(await browser.evaluate(`JSON.stringify({
      sent: window.__sent,
      started: !document.body.innerText.includes("Choose a level") && document.querySelector("canvas") !== null,
      scripts: performance.getEntriesByType("resource").map((r) => r.name).filter((n) => n.includes("rastro")),
    })`));
  }

  for (const hash of ["", "#rastro=", "#other=1", "?rastro=a-key"]) {
    const { sent, started, scripts } = await play(hash);
    assert.ok(started, `the level started with "${hash}"`);
    assert.deepEqual({ sent, scripts }, { sent: [], scripts: [] }, `nothing is recorded with "${hash}"`);
  }

  const { sent, started } = await play("#rastro=a%20key");
  assert.ok(started, "the level started from the private link");
  assert.ok(sent.length > 0, "the private link records");
  assert.ok(sent.every(({ to }) => to === `${collector}v1/logs?key=a%20key`), "the key is sent to the collector");
  const bodies = sent.map(({ body }) => body).join();
  assert.ok(bodies.includes("level.started") && bodies.includes("ux.click"), "both layers are recorded");
  assert.ok(!bodies.includes("a key") && !bodies.includes("a%20key"), "the key is not in the events");
  console.log("recording: ok");
} finally {
  await browser.close();
}
