// Shared by the browser scripts: start a headless Chrome and talk to its page
// over the DevTools protocol. Needs Node 22+ (built-in WebSocket).
//
// env: GL      Chrome GL flag      (default --use-angle=swiftshader, software;
//                                   --use-angle=metal uses the GPU on macOS)
//      CHROME  Chrome binary       (default: the macOS app path)
//      FONT    draw the page in this font instead of the system's (Linux's
//              and Windows' are wider than a Mac's; Verdana is wider still)
//      FRAME_DELAY  hold every animation frame back this many ms, as a slow
//              graphics renderer does (GitHub's runners); Elm redraws the
//              page on animation frames, so the page changes later too
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// The page Chrome shows on this DevTools port, once there is one (10 s at
// most, unless `patience` says otherwise). Chrome can list other targets
// before its page.
export async function findPage(port, patience = 50) {
  for (let i = 0; i < patience; i++) {
    try {
      const targets = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      const page = targets.find((t) => t.type === "page");
      if (page) return page;
    } catch {}
    await sleep(200);
  }
  throw new Error(`no Chrome page on DevTools port ${port}`);
}

// Stop a Chrome this script started and, once it has exited (it writes to
// its profile until then), delete its profile folder. One that hasn't quit
// after 5 s is killed.
export async function stopChrome(chrome, profile) {
  if (chrome.exitCode === null && chrome.signalCode === null) {
    const exited = new Promise((r) => chrome.once("exit", r));
    const force = setTimeout(() => chrome.kill("SIGKILL"), 5000);
    chrome.kill();
    await exited;
    clearTimeout(force);
  }
  // Chrome's helper processes can outlive it for a moment, so retry.
  rmSync(profile, { recursive: true, force: true, maxRetries: 10, retryDelay: 100 });
}

// Start Chrome on the given DevTools port and wait for its page. `patience`
// is how many times to look for it, 200 ms apart. About 1 start in 60 hangs
// (alive, silent, its port never open), so a Chrome that shows no page is
// stopped and a fresh one started, three in all.
export async function startChrome(port, extraArgs = [], patience = 50) {
  for (let attempt = 1; ; attempt++) {
    try {
      return await startOnce(port, extraArgs, patience);
    } catch (error) {
      if (attempt === 3) throw error;
      console.error(`${error.message}; starting a fresh Chrome (${attempt + 1} of 3)`);
    }
  }
}

async function startOnce(port, extraArgs, patience) {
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
      ...extraArgs,
      "about:blank",
    ],
    { stdio: "ignore" },
  );
  try {
    return { chrome, profile, page: await findPage(port, patience) };
  } catch (error) {
    await stopChrome(chrome, profile);
    throw error;
  }
}

// Start Chrome on the given DevTools port and connect to its page. Returns
// { evaluate, send, screenshot, close }. Always call close(). `extraArgs`
// are more Chrome flags (touch.mjs uses them to say what pointing
// device the machine has, since CI's machines have none).
export async function openBrowser(port, extraArgs = []) {
  const { chrome, profile, page } = await startChrome(port, extraArgs);
  const close = () => stopChrome(chrome, profile);
  try {
    const ws = new WebSocket(page.webSocketDebuggerUrl);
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
    const screenshot = async () => Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64");
    await send("Page.enable");
    if (process.env.FONT) {
      const css = `* { font-family: ${JSON.stringify(process.env.FONT)}, sans-serif !important; }`;
      const source = `addEventListener("DOMContentLoaded", () => { const s = document.createElement("style"); s.textContent = ${JSON.stringify(css)}; document.head.append(s); })`;
      await send("Page.addScriptToEvaluateOnNewDocument", { source });
    }
    if (process.env.FRAME_DELAY) {
      const source = `{ const real = requestAnimationFrame; window.requestAnimationFrame = (f) => real(() => setTimeout(() => real(f), ${Number(process.env.FRAME_DELAY)})); }`;
      await send("Page.addScriptToEvaluateOnNewDocument", { source });
    }
    return {
      send,
      evaluate,
      screenshot,
      close: async () => {
        ws.close();
        await close();
      },
    };
  } catch (error) {
    await close();
    throw error;
  }
}

// The renderer Chrome is using (shows whether the GPU or software rendering
// was used).
export const rendererExpression = `(() => {
  const gl = document.createElement("canvas").getContext("webgl");
  const d = gl && gl.getExtension("WEBGL_debug_renderer_info");
  return d ? gl.getParameter(d.UNMASKED_RENDERER_WEBGL) : "unknown";
})()`;
