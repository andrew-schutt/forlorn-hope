// Shared by the browser scripts: start a headless Chrome and talk to its page
// over the DevTools protocol. Needs Node 22+ (built-in WebSocket).
//
// env: GL      Chrome GL flag      (default --use-angle=swiftshader, software;
//                                   --use-angle=metal uses the GPU on macOS)
//      CHROME  Chrome binary       (default: the macOS app path)
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Start Chrome on the given DevTools port and connect to its page. Returns
// { evaluate, send, screenshot, close }. Always call close(). `extraArgs`
// are more Chrome flags (desktop-only.mjs uses them to say what pointing
// device the machine has, since CI's machines have none).
export async function openBrowser(port, extraArgs = []) {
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
  const close = async () => {
    chrome.kill();
    await sleep(300);
    rmSync(profile, { recursive: true, force: true });
  };
  try {
    let targets = [];
    for (let i = 0; i < 50 && !targets.length; i++) {
      try {
        targets = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      } catch {}
      if (!targets.length) await sleep(200);
    }
    const page = targets.find((t) => t.type === "page");
    if (!page) throw new Error(`no Chrome page on DevTools port ${port}`);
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
