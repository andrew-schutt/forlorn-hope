// Check what a player without WebGL sees (Phase 9): a plain message, not a
// game with a blank board. And that a browser with WebGL gets the game and
// no message.
//
// usage: node tools/browser/no-webgl.mjs
//
// Needs `npm run dev` running and Node 22+. Starts Chrome twice: once with
// --disable-3d-apis (no WebGL at all), once as the other scripts do.
// Prints a line per check and exits 1 if any failed.
//
// env: URL (default http://localhost:5173/), PORT (DevTools, default 9440),
//      GL, CHROME: see cdp.mjs (GL is replaced for the no-WebGL run)
import { openBrowser, sleep } from "./cdp.mjs";

const url = process.env.URL || "http://localhost:5173/";
const port = Number(process.env.PORT || "9440");
const usualGl = process.env.GL;

const page = `({
  webgl: Boolean(document.createElement("canvas").getContext("webgl")),
  message: !document.getElementById("no-webgl").hidden,
  messageText: document.getElementById("no-webgl").innerText,
  game: Boolean(document.querySelector("main")),
})`;

async function look(gl, devToolsPort) {
  if (gl === undefined) delete process.env.GL;
  else process.env.GL = gl;
  const browser = await openBrowser(String(devToolsPort));
  try {
    await browser.send("Page.navigate", { url });
    await sleep(2000);
    return await browser.evaluate(page);
  } finally {
    await browser.close();
  }
}

let failed = false;
function check(step, ok) {
  console.log(`${ok ? "ok  " : "FAIL"} ${step}`);
  if (!ok) failed = true;
}

const without = await look("--disable-3d-apis", port);
check("without WebGL (the browser really has none)", !without.webgl);
check("without WebGL: the message is shown and says why", without.message && without.messageText.includes("WebGL"));
check("without WebGL: the game doesn't start", !without.game);

const usual = await look(usualGl, port + 1);
check("with WebGL: the game starts and the message stays hidden", usual.webgl && usual.game && !usual.message);

process.exit(failed ? 1 : 0);
