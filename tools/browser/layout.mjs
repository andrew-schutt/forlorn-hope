// Check that the whole board is on screen, at a few common window sizes and
// pixel densities, so the fold problem (Phase 8: the board started halfway
// down a 720 px window with its bottom rows cut off) can't come back.
//
// usage: node tools/browser/layout.mjs [options]
//
//   --levels "A,B"   only these levels (default: every level in the game)
//   --shard K/N      only the Kth of N equal shares of those levels (CI spreads
//                    them over N machines; see shard.mjs)
//   --sizes  "WxH@D,..."  window sizes in CSS pixels, with the device pixel
//                    ratio after @ (default
//                    "1280x720@1,1440x900@1,1920x1080@1,1280x720@2,1440x900@2,390x844@2,844x390@2,360x640@2,768x1024@2")
//   --jobs N         pages checked at once (default 4)
//   --shots DIR      save a screenshot per level and size into DIR
//
// For each level and size it opens the level at ?level=<name> (dev server
// only) in a headless Chrome whose window is set to that size and density,
// waits for the board to be drawn, and checks:
//
//   1. the page doesn't scroll, either way;
//   2. the side panel's content fits in it (nothing in the HUD needs a
//      scroll either); in a phone- or tablet-sized window (smaller than
//      1280 x 720) the HUD may scroll up and down, but not sideways;
//      Checked with each unit selected in turn, since their descriptions
//      differ in length;
//   3. the canvas lies wholly inside the window;
//   4. the canvas draws at the device's resolution: its drawing buffer is
//      its CSS size times the pixel ratio (to within a pixel);
//   5. the board itself is on the canvas: a screenshot of the canvas is
//      decoded in the page and the box around every pixel that isn't the
//      background colour must not touch the canvas's edge (if it did, part
//      of the board would be cut off);
//   6. the board fills the frame: that box is at least 90% of the canvas's
//      width or 90% of its height, and its middle is within 3% of the
//      canvas's middle, both ways (before Phase 8 the board filled 86% of
//      the width and 63% of the height, 5% below the middle);
//   7. in a window of at least 1280 x 720, "Start assault" is still wholly
//      in view after ordering an army in several runs, which the HUD lists
//      (Phase 11: Crossroads' queue pushed it off the bottom), and with
//      every road holding the panel isn't too wide, even in a slightly wider
//      font (Phase 12: the countdown on Hold was, on CI's machines only);
//   8. at 1280 x 720 and 1440 x 900, with that army queued, whatever the pointer finds on the board (each
//      tower, gate and tar pit) is described wholly in view, and Start
//      assault stays in view too (Phase 12: The Last Keep's panel ran off
//      the bottom);
//   9. the board shows the gold of tower studs exactly where the panel
//      explains them (Phase 12: nothing noticed when they weren't drawn).
//
// The army has both steps of every upgrade (Phase 12), whose names make each
// unit's description as long as it gets.
//
// It prints one line per level and size and exits 0 only if every check
// passed (1 otherwise, 2 for bad usage). Needs `npm run dev` running and
// Node 22+. env: URL (default http://localhost:5173/), PORT (first DevTools
// port, default 9500), GL, CHROME (see cdp.mjs).
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { openBrowser, sleep } from "./cdp.mjs";
import { parseShard, takeShard } from "./shard.mjs";

const args = process.argv.slice(2);
const option = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
};
const known = new Set(["levels", "shard", "sizes", "jobs", "shots"]);
for (let i = 0; i < args.length; i += 2) {
  if (!args[i].startsWith("--") || !known.has(args[i].slice(2)) || i + 1 >= args.length) {
    console.error(`unknown or incomplete option: ${args[i]} (see the top of tools/browser/layout.mjs)`);
    process.exit(2);
  }
}
const sizes = option("sizes", "1280x720@1,1440x900@1,1920x1080@1,1280x720@2,1440x900@2,390x844@2,844x390@2,360x640@2,768x1024@2")
  .split(",")
  .map((text) => {
    const match = text.trim().match(/^(\d+)x(\d+)@([\d.]+)$/);
    if (!match) {
      console.error(`bad size: ${text} (expected e.g. 1280x720@2)`);
      process.exit(2);
    }
    return { width: Number(match[1]), height: Number(match[2]), ratio: Number(match[3]) };
  });
const shard = option("shard", null) === null ? null : parseShard(option("shard", null));
if (option("shard", null) !== null && !shard) {
  console.error(`bad --shard: ${option("shard", null)} (expected e.g. 2/5)`);
  process.exit(2);
}
const jobs = Math.max(1, Number(option("jobs", "4")));
const shotsDir = option("shots", null);
const baseUrl = process.env.URL || "http://localhost:5173/";
const firstPort = Number(process.env.PORT || "9500");
if (shotsDir) mkdirSync(shotsDir, { recursive: true });

// The background colour of the canvas (BoardView.scene) and of the page.
const background = [29, 31, 36];
const minFill = 0.9;

// Below the smallest desktop window (1280 x 720), a phone or tablet: the
// HUD may scroll up and down inside its own area (the page itself still
// mustn't), since a phone's screen can't hold it all beside or below the
// board. At 1280 x 720 and up it must fit with no scroll, as before.
const phoneSized = (window) => window.width < 1280 || window.height < 720;
const maxOffCentre = 0.03;

// A save with every level won well enough to pay for all training.
const trainedSave = () => {
  const names = JSON.parse(readFileSync(new URL("./par-armies.json", import.meta.url), "utf8")).map((level) => level.name);
  const kinds = ["footman", "ram", "scout", "shieldbearer", "sapper", "catapult", "priest"];
  return JSON.stringify({
    version: 1,
    won: names,
    best: Object.fromEntries(names.map((name) => [name, { budgetLeft: 9999, survivors: 999 }])),
    army: Object.fromEntries(kinds.map((kind) => [kind, ["former", "former"]])),
  });
};

async function gameLevels(port) {
  const browser = await openBrowser(port);
  try {
    await browser.send("Page.navigate", { url: baseUrl });
    for (let i = 0; i < 50; i++) {
      const names = await browser.evaluate(`[...document.querySelectorAll(".levels li button")].map((b) => b.textContent.trim())`);
      if (names.length) return names;
      await sleep(200);
    }
    throw new Error("the level list never appeared");
  } finally {
    await browser.close();
  }
}

// What the page says about its own layout, in CSS pixels.
const measure = `(() => {
  const canvas = document.querySelector(".board canvas");
  const panel = document.querySelector(".hud");
  const root = document.scrollingElement || document.documentElement;
  const rect = canvas ? canvas.getBoundingClientRect() : null;
  return {
    window: { width: innerWidth, height: innerHeight, ratio: devicePixelRatio },
    page: { scrollWidth: root.scrollWidth, scrollHeight: root.scrollHeight },
    panel: panel ? { scrollHeight: panel.scrollHeight, clientHeight: panel.clientHeight, scrollWidth: panel.scrollWidth, clientWidth: panel.clientWidth } : null,
    canvas: rect ? { left: rect.left, top: rect.top, width: rect.width, height: rect.height, bufferWidth: canvas.width, bufferHeight: canvas.height } : null,
  };
})()`;

// Wait until the page shows what a click did. Elm redraws on the next
// animation frame, asked for before these two, so this holds however slow
// frames are. (A fixed 60 ms was too short on GitHub's runners: the queue
// read as empty, and each unit's text may have been measured too early.)
const redrawn = `() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)))`;

// Every click makes Elm draw the whole 3D board again, which takes a software
// renderer (GitHub's) up to half a second a frame: most of this script's time
// there. The checks that click only read the HUD, so the board isn't drawn
// while they do. `window.boardDrawing` turns it off and on, and counts the
// draws made while it is on. Waits for frames are unaffected.
const controlDrawing = `(() => {
  const drawing = (window.boardDrawing = { on: true, draws: 0 });
  for (const context of [WebGLRenderingContext, WebGL2RenderingContext]) {
    for (const name of ["clear", "drawArrays", "drawElements"]) {
      const real = context.prototype[name];
      context.prototype[name] = function (...args) {
        if (!drawing.on) return;
        if (name !== "clear") drawing.draws++;
        return real.apply(this, args);
      };
    }
  }
  return true;
})()`;

// Select each unit in turn, ending on the first again, and say with which
// one the panel overflows most, and by how much. The board is drawn again
// for the last of these clicks, since its picture is taken next; `drawn` is
// how many draw calls that took.
const everyUnit = `(async () => {
  const redrawn = ${redrawn};
  const panel = document.querySelector(".hud");
  const buttons = () => [...panel.querySelectorAll("button")].filter((b) => /\\(cost \\d+/.test(b.textContent) && !b.textContent.startsWith("Rally"));
  const units = buttons().map((b) => b.textContent.split(" (")[0]);
  let worst = { unit: "none", over: 0 };
  const order = [...units, units[0]];
  boardDrawing.on = false;
  for (const [i, unit] of order.entries()) {
    if (i === order.length - 1) Object.assign(boardDrawing, { on: true, draws: 0 });
    buttons().find((b) => b.textContent.startsWith(unit + " (")).click();
    await redrawn();
    const over = panel.scrollHeight - panel.clientHeight;
    if (over > worst.over) worst = { unit, over };
  }
  return { ...worst, drawn: boardDrawing.draws };
})()`;

// Tell every road to hold, which adds a Charge button to each and ", held" to
// the queue, so this is the panel at its fullest. Then order one of each unit
// in turn (four runs at least, if the budget lasts), and say how far the panel
// overflows sideways and where the button that starts the assault is. Nothing looks at the
// board after this, so it isn't drawn.
const orderAndFindStart = `(async () => {
  const redrawn = ${redrawn};
  boardDrawing.on = false;
  const buttons = () => [...document.querySelectorAll(".hud button")];
  const units = buttons().filter((b) => /\\(cost \\d+/.test(b.textContent) && !b.textContent.startsWith("Rally")).map((b) => b.textContent.split(" (")[0]);
  const holds = () => buttons().filter((b) => b.textContent === "Hold");
  while (holds().length) {
    holds()[0].click();
    await redrawn();
  }
  for (let i = 0; i < Math.max(4, units.length); i++) {
    buttons().find((b) => b.textContent.startsWith(units[i % units.length] + " (")).click();
    await redrawn();
    const send = buttons().filter((b) => b.textContent.startsWith("Deploy to"));
    send[i % send.length].click();
    await redrawn();
  }
  const rect = buttons().find((b) => b.textContent === "Start assault").getBoundingClientRect();
  const panel = document.querySelector(".hud");
  const held = [...document.querySelectorAll(".hud .queue-run")].filter((run) => run.textContent.includes(", held")).length;
  const sideways = panel.scrollWidth - panel.clientWidth;
  // System fonts differ in width: a row that just fits here can be too wide
  // on another computer. So measure again with every letter a little wider.
  // (Buttons don't inherit letter spacing.)
  const wider = document.head.appendChild(document.createElement("style"));
  wider.textContent = ".hud, .hud button { letter-spacing: 0.05em; }";
  const sidewaysWide = panel.scrollWidth - panel.clientWidth;
  wider.remove();
  return { held, sideways, sidewaysWide, runs: document.querySelectorAll(".hud .queue-run").length, top: rect.top, bottom: rect.bottom, height: innerHeight };
})()`;

// Decode a PNG screenshot of the canvas in the page and return the box, in
// screenshot pixels, around every pixel that isn't the background colour, and
// how many pixels have the colour of a tower's gold studs (Render.Structures).
const contentBox = (base64) => `(async () => {
  const image = new Image();
  image.src = "data:image/png;base64,${base64}";
  await image.decode();
  const c = document.createElement("canvas");
  c.width = image.width;
  c.height = image.height;
  const g = c.getContext("2d");
  g.drawImage(image, 0, 0);
  const { data } = g.getImageData(0, 0, c.width, c.height);
  const bg = ${JSON.stringify(background)};
  let left = c.width, right = -1, top = c.height, bottom = -1, gold = 0;
  for (let y = 0; y < c.height; y++) {
    for (let x = 0; x < c.width; x++) {
      const i = (y * c.width + x) * 4;
      if (Math.abs(data[i] - 255) + Math.abs(data[i + 1] - 205) + Math.abs(data[i + 2] - 70) <= 12) gold++;
      const diff = Math.abs(data[i] - bg[0]) + Math.abs(data[i + 1] - bg[1]) + Math.abs(data[i + 2] - bg[2]);
      if (diff > 24) {
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
  }
  return { width: c.width, height: c.height, gold, box: right < 0 ? null : { left, right, top, bottom } };
})()`;

async function check(level, size, port) {
  const started = Date.now();
  const label = `${level} @ ${size.width}x${size.height}@${size.ratio}`;
  const failures = [];
  const browser = await openBrowser(port);
  try {
    await browser.send("Emulation.setDeviceMetricsOverride", { width: size.width, height: size.height, deviceScaleFactor: size.ratio, mobile: false });
    await browser.send("Page.enable");
    await browser.send("Page.addScriptToEvaluateOnNewDocument", { source: `localStorage.setItem("forlorn-hope.progress", ${JSON.stringify(trainedSave())});` });
    await browser.send("Page.navigate", { url: `${baseUrl}?level=${encodeURIComponent(level)}` });
    let found = false;
    for (let i = 0; i < 75 && !found; i++) {
      await sleep(200);
      found = await browser.evaluate(`Boolean(document.querySelector(".board canvas")) && (document.querySelector(".hud")?.innerText || "").includes(${JSON.stringify(level)})`);
    }
    if (!found) throw new Error(`the page didn't open "${level}" with a board (is this the dev server?)`);
    if (!(await browser.evaluate(`document.querySelector(".unit-description").textContent.includes("Trained:")`))) failures.push("the army isn't trained, so the longest unit descriptions weren't checked");
    // Let a few frames draw.
    await browser.evaluate(`new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(r, 200))))`);
    const m = await browser.evaluate(measure);

    if (m.window.width !== size.width || m.window.height !== size.height || m.window.ratio !== size.ratio) {
      failures.push(`the window is ${m.window.width}x${m.window.height}@${m.window.ratio}, not the size asked for`);
    }
    if (m.page.scrollWidth > m.window.width || m.page.scrollHeight > m.window.height) {
      failures.push(`the page scrolls: it is ${m.page.scrollWidth}x${m.page.scrollHeight} in a ${m.window.width}x${m.window.height} window`);
    }
    if (!m.panel) {
      failures.push("there is no HUD panel");
    } else if (m.panel.scrollWidth > m.panel.clientWidth + 1 || (m.panel.scrollHeight > m.panel.clientHeight + 1 && !phoneSized(m.window))) {
      failures.push(`the HUD doesn't fit its panel: ${m.panel.scrollWidth}x${m.panel.scrollHeight} of content in ${m.panel.clientWidth}x${m.panel.clientHeight}`);
    }
    await browser.evaluate(controlDrawing);
    // The panel again with each unit selected (the first one again last).
    if (!phoneSized(m.window)) {
      const tallest = await browser.evaluate(everyUnit);
      if (tallest.over > 1) failures.push(`the HUD doesn't fit its panel with ${tallest.unit} selected: ${tallest.over} px too tall`);
      if (!tallest.drawn) failures.push("the board wasn't drawn again before its picture was taken");
    }
    const c = m.canvas;
    const inWindow = c.left >= 0 && c.top >= 0 && c.left + c.width <= m.window.width + 0.5 && c.top + c.height <= m.window.height + 0.5;
    if (!inWindow) {
      failures.push(`the canvas (${Math.round(c.width)}x${Math.round(c.height)} at ${Math.round(c.left)},${Math.round(c.top)}) runs outside the window`);
    }
    if (Math.abs(c.bufferWidth - c.width * size.ratio) > 1 || Math.abs(c.bufferHeight - c.height * size.ratio) > 1) {
      failures.push(`the canvas draws ${c.bufferWidth}x${c.bufferHeight} pixels for ${c.width}x${c.height} CSS pixels at ratio ${size.ratio}`);
    }

    // The board on the canvas: only the part inside the window can be
    // captured, so this runs only when the canvas is wholly inside it.
    if (inWindow) {
      // Hide whatever isn't the game (the dev server's Elm debugger puts a
      // badge in the bottom-right corner, over the board) so only the board
      // is measured.
      // (The debugger draws it inside the app's own node, beside main.)
      await browser.evaluate(`(() => {
        for (let inside = document.querySelector("main"); inside && inside !== document.body; inside = inside.parentElement) {
          for (const sibling of inside.parentElement.children) if (sibling !== inside) sibling.style.visibility = "hidden";
        }
        return true;
      })()`);
      const shot = await browser.send("Page.captureScreenshot", {
        format: "png",
        clip: { x: c.left, y: c.top, width: c.width, height: c.height, scale: 1 },
      });
      if (shotsDir) {
        writeFileSync(join(shotsDir, `${level.replace(/[^A-Za-z0-9]+/g, "-")}-${size.width}x${size.height}@${size.ratio}.png`), Buffer.from(shot.data, "base64"));
      }
      const pixels = await browser.evaluate(contentBox(shot.data));
      const b = pixels.box;
      const studs = await browser.evaluate(`document.querySelector(".hud").textContent.includes("Gold studs")`);
      if (studs && pixels.gold < 4) failures.push(`the panel explains gold studs, but only ${pixels.gold} pixels of the board are gold`);
      if (!studs && pixels.gold >= 4) failures.push(`${pixels.gold} pixels of the board are gold, though the panel mentions no studs`);
      if (!b) {
        failures.push("nothing is drawn on the canvas");
      } else {
        const edge = [];
        if (b.left <= 0) edge.push("left");
        if (b.top <= 0) edge.push("top");
        if (b.right >= pixels.width - 1) edge.push("right");
        if (b.bottom >= pixels.height - 1) edge.push("bottom");
        if (edge.length) failures.push(`the board is cut off at the canvas's ${edge.join(", ")} edge`);
        const fillX = (b.right - b.left + 1) / pixels.width;
        const fillY = (b.bottom - b.top + 1) / pixels.height;
        if (fillX < minFill && fillY < minFill) {
          failures.push(`the board fills only ${Math.round(fillX * 100)}% of the canvas's width and ${Math.round(fillY * 100)}% of its height`);
        }
        const offX = ((b.left + b.right) / 2 - pixels.width / 2) / pixels.width;
        const offY = ((b.top + b.bottom) / 2 - pixels.height / 2) / pixels.height;
        if (Math.abs(offX) > maxOffCentre || Math.abs(offY) > maxOffCentre) {
          failures.push(`the board is off-centre by ${Math.round(offX * 100)}% across and ${Math.round(offY * 100)}% down`);
        }
      }
    }
    if (size.width >= 1280 && size.height >= 720) {
      const start = await browser.evaluate(orderAndFindStart);
      if (!start.runs) failures.push("ordering units queued nothing, so the check with a queue shows nothing");
      if (start.held !== start.runs) failures.push(`only ${start.held} of ${start.runs} queued runs show as held, though every road holds`);
      if (start.sideways > 0) failures.push(`with every road holding, the panel is ${start.sideways} px too wide`);
      if (start.sidewaysWide > 0) failures.push(`with every road holding and a slightly wider font, the panel is ${start.sidewaysWide} px too wide`);
      if (start.top < 0 || start.bottom > start.height) {
        failures.push(`with ${start.runs} runs queued, Start assault is out of view: ${Math.round(start.top)} to ${Math.round(start.bottom)} in a ${start.height} px window`);
      }
      // Slow (about 10 s), so only where room is shortest.
      if (size.height <= 900 && size.ratio === 1) {
        const pointed = await browser.evaluate(pointEverywhere);
        if (!pointed.seen) failures.push("pointing at the board described nothing, so the check of descriptions shows nothing");
        if (pointed.hidden.length) failures.push(`${pointed.hidden.length} out of view while pointing at the board, such as ${pointed.hidden[0]}`);
      }
    }
  } catch (error) {
    failures.push(`error: ${error.message || error}`);
  } finally {
    await browser.close();
  }
  return { label, failures, seconds: ((Date.now() - started) / 1000).toFixed(1) };
}

// Sweep the pointer over the board and, for each different description it
// brings up, say if the text or Start assault is out of view.
const pointEverywhere = `(async () => {
  const canvas = document.querySelector(".board canvas");
  const area = canvas.getBoundingClientRect();
  const seen = new Set();
  const hidden = [];
  for (let down = 0.03; down < 1; down += 0.05) {
    for (let across = 0.02; across < 1; across += 0.035) {
      const at = { clientX: area.left + area.width * across, clientY: area.top + area.height * down, bubbles: true };
      canvas.dispatchEvent(new MouseEvent("mousemove", at));
      // Elm asks for its frame while handling the event, so before this does.
      await new Promise((resolve) => requestAnimationFrame(() => setTimeout(resolve, 0)));
      const info = document.querySelector(".hud .hover-info");
      if (!info || seen.has(info.textContent)) continue;
      seen.add(info.textContent);
      const start = [...document.querySelectorAll(".hud button")].find((b) => b.textContent === "Start assault");
      for (const [name, box] of [["the text", info.getBoundingClientRect()], ["Start assault", start.getBoundingClientRect()]]) {
        if (box.top < 0 || box.bottom > innerHeight) hidden.push(name + " at " + Math.round(box.top) + " to " + Math.round(box.bottom) + ", pointing at: " + info.textContent.slice(0, 40));
      }
    }
  }
  return { seen: seen.size, hidden };
})()`;

const allLevels = option("levels", null)?.split(",").map((n) => n.trim()) || (await gameLevels(firstPort));
const levels = shard ? takeShard(allLevels, shard) : allLevels;
const cases = levels.flatMap((level) => sizes.map((size) => ({ level, size })));
const results = new Array(cases.length);
let next = 0;
await Promise.all(
  Array.from({ length: Math.min(jobs, cases.length) }, async (_, slot) => {
    while (next < cases.length) {
      const i = next++;
      results[i] = await check(cases[i].level, cases[i].size, firstPort + 1 + slot);
      const r = results[i];
      console.log(r.failures.length ? `FAIL ${r.label}\n${r.failures.map((f) => `     - ${f}`).join("\n")}` : `ok   ${r.label} (${r.seconds} s)`);
    }
  }),
);
const failed = results.filter((r) => r.failures.length).length;
console.log(`\n${results.length - failed} of ${results.length} layouts ok`);
process.exit(failed ? 1 : 0);
