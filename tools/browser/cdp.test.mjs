// Tests for cdp.mjs, with a stand-in for Chrome (no browser needed).
// usage: node --test tools/browser/cdp.test.mjs
//
// All three bugs were found on 2026-12-24, when layout.mjs crashed part-way
// through on a busy machine.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { createServer } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { findPage, startChrome, stopChrome } from "./cdp.mjs";

test("findPage keeps waiting while Chrome lists targets but no page yet", async () => {
  const page = { type: "page", webSocketDebuggerUrl: "ws://page" };
  let asked = 0;
  const server = createServer((_, response) => {
    asked += 1;
    response.end(JSON.stringify(asked < 3 ? [{ type: "service_worker" }] : [{ type: "service_worker" }, page]));
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  try {
    assert.deepEqual(await findPage(server.address().port), page);
  } finally {
    server.closeAllConnections();
    server.close();
  }
});

test("stopChrome waits for a slow Chrome to exit before deleting its profile", async () => {
  const profile = mkdtempSync(join(tmpdir(), "forlorn-hope-cdp-test-"));
  // Asked to quit, this one goes on writing to its profile for 900 ms,
  // making the folder again if it is gone.
  const slow = spawn(
    process.execPath,
    [
      "-e",
      `const fs = require("fs"), dir = process.argv[1] + "/Default";
       const write = () => { fs.mkdirSync(dir, { recursive: true }); fs.writeFileSync(dir + "/" + Date.now() + Math.random(), "x"); };
       process.on("SIGTERM", () => { setInterval(write, 5); setTimeout(() => process.exit(0), 900); });
       setInterval(() => {}, 1000);
       console.log("ready");`,
      profile,
    ],
    { stdio: ["ignore", "pipe", "ignore"] },
  );
  await new Promise((r) => slow.stdout.once("data", r));
  try {
    await stopChrome(slow, profile);
    assert.notEqual(slow.exitCode, null, "it had not exited yet");
    assert.equal(existsSync(profile), false, "its profile is still there");
  } finally {
    slow.kill("SIGKILL");
    rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
  }
});

test("startChrome starts a fresh Chrome when one never opens its port", async () => {
  // About 1 start in 60 hung like this: alive, silent, port refused. This
  // stand-in hangs the first time it is run and works the second.
  const folder = mkdtempSync(join(tmpdir(), "forlorn-hope-cdp-test-"));
  const fake = join(folder, "chrome.cjs");
  writeFileSync(
    fake,
    `#!${process.execPath}
     const fs = require("fs"), http = require("http");
     fs.writeFileSync(${JSON.stringify(folder)} + "/run-" + process.pid, "");
     const runs = fs.readdirSync(${JSON.stringify(folder)}).filter((name) => name.startsWith("run-")).length;
     const port = Number(process.argv.find((a) => a.startsWith("--remote-debugging-port=")).split("=")[1]);
     if (runs > 1) http.createServer((_, r) => r.end('[{"type":"page","webSocketDebuggerUrl":"ws://page"}]')).listen(port, "127.0.0.1");
     setInterval(() => {}, 1000);`,
    { mode: 0o755 },
  );
  const before = process.env.CHROME;
  process.env.CHROME = fake;
  try {
    const started = await startChrome(9399, [], 5);
    await stopChrome(started.chrome, started.profile);
    assert.equal(started.page.type, "page");
    assert.equal(readdirSync(folder).filter((name) => name.startsWith("run-")).length, 2);
  } finally {
    if (before === undefined) delete process.env.CHROME;
    else process.env.CHROME = before;
    rmSync(folder, { recursive: true, force: true });
  }
});
