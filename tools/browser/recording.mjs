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
  };
  // What is sent as the page goes away.
  const beacon = navigator.sendBeacon.bind(navigator);
  navigator.sendBeacon = (to, body) => {
    if (!String(to).startsWith(${JSON.stringify(collector)})) return beacon(to, body);
    window.__sent.push({ to: String(to), body });
    return true;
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

/** Wait for something on the page to be true, or for the time to run out. */
async function until(expression, ms) {
  for (const end = Date.now() + ms; Date.now() < end; await sleep(100)) {
    if (await browser.evaluate(expression)) return;
  }
}

async function play(url) {
  await browser.send("Page.navigate", { url });
  await until(`[...document.querySelectorAll("button")].some((b) => b.innerText.includes("The Approach"))`, 10_000);
  return playHere(url);
}

async function playHere(url) {
  await press("button", "The Approach");
  // Rastro sends every 5 s. A page that should send nothing gets the whole wait.
  await until(`window.__sent.some(({ body }) => body.includes("level.started"))`, 6500);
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
  const [session, ...others] = valuesOf(sent, "session.id");
  assert.ok(session && others.length === 0, `one session ${when}`);
  return session;
}

/** The different values an attribute has in what was sent. */
function valuesOf(sent, key) {
  const records = sent.flatMap(({ body }) => JSON.parse(body).resourceLogs.flatMap((r) => r.scopeLogs.flatMap((l) => l.logRecords)));
  return [...new Set(records.map(({ attributes }) => attributes.find((a) => a.key === key)?.value.stringValue))];
}

/** What Rastro keeps in the browser: privacy.html says only this tab's number. */
const kept = async () =>
  JSON.parse(await browser.evaluate(`JSON.stringify([sessionStorage, localStorage].map((s) => Object.keys(s).filter((k) => k.startsWith("rastro."))))`));

function notRecorded({ sent, scripts }, when) {
  assert.deepEqual({ sent, scripts }, { sent: [], scripts: [] }, `nothing is sent or downloaded ${when}`);
}

try {
  await browser.send("Page.addScriptToEvaluateOnNewDocument", { source: watch });
  notRecorded(await play(`http://localhost:${port}/`), "on another host");
  const visit = recorded(await play(hosted), "on the hosted game");
  assert.equal(recorded(await play(hosted), "after a reload"), visit, "a reload is the same visit");
  assert.deepEqual(await kept(), [["rastro.forlorn-hope.session"], []], "a number for this tab is kept, and none for the player");

  // Opting out in another tab. A frame stands in for it: a page hears of a
  // change to localStorage from either.
  await browser.evaluate(`new Promise((done) => {
    const other = document.createElement("iframe");
    other.src = "privacy.html";
    other.onload = () => { other.contentDocument.getElementById("toggle").click(); setTimeout(() => { window.__sent = []; done(); }, 500); };
    document.body.append(other);
  })`);
  await browser.evaluate(`void document.querySelector("iframe").remove()`);
  await press("button", "Deploy to");
  await sleep(6500);
  assert.deepEqual(JSON.parse(await browser.evaluate("JSON.stringify(window.__sent)")), [], "opting out in another tab stops this one");
  assert.deepEqual(await kept(), [[], []], "opting out in another tab forgets this one's number");
  assert.ok(await browser.evaluate(`document.querySelector(".hud") !== null`), "and its level goes on");
  notRecorded(await play(hosted), "after opting out in another tab");
  assert.deepEqual(await kept(), [[], []], "leaving the page doesn't bring the number back");
  await browser.evaluate(`void localStorage.removeItem("forlorn-hope.no-recording")`);

  // Opt out the way a player does: from the list's link.
  await browser.send("Page.navigate", { url: hosted });
  await sleep(2000);
  await press("a", "What this game records");
  await sleep(1000);
  await press("button", "Turn recording off");
  assert.ok(await browser.evaluate(`document.body.innerText.includes("Recording is off in this browser.")`), "the page says so");
  assert.deepEqual(await kept(), [[], []], "opting out forgets this tab's number");

  // Back brings the game page back as it was, still recording, unless it checks again.
  await browser.evaluate("void setTimeout(() => history.back())");
  await sleep(3000);
  notRecorded(await playHere("the page before"), "after opting out and going back");
  notRecorded(await play(hosted), "after opting out");

  await browser.send("Page.navigate", { url: `${hosted}privacy.html` });
  await sleep(1000);
  await press("button", "Turn recording on");
  assert.notEqual(recorded(await play(hosted), "after opting back in"), visit, "opting back in is a new visit");
  console.log("recording: ok");
} finally {
  await browser.close();
}
