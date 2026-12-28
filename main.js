import { Elm } from "./src/Main.elm";
import { collector, forgetVisit, shouldRecord } from "./recording.js";

// For test runs only: on the dev server, ?level=<name> starts that level at
// once (tools/browser/levels.mjs uses it). A production build passes null.
const testLevel = import.meta.env.DEV ? new URLSearchParams(window.location.search).get("level") : null;

// A seed per visit, so first attempts don't all roll the same. A test level
// gets none: the game then uses its fixed seed, and test runs repeat.
const seed = testLevel === null ? Math.floor(Math.random() * 2 ** 31) : null;

// Saved progress (the won levels' names and best results; src/SavedProgress.elm has the
// format). localStorage can be missing or refuse access (private windows,
// blocked site data), and what is stored can be anything, so every step
// may fail: the game then starts with nothing won, and its own decoder
// ignores a value it can't read.
const progressKey = "forlorn-hope.progress";

function loadProgress() {
  try {
    const stored = window.localStorage.getItem(progressKey);
    return stored === null ? null : JSON.parse(stored);
  } catch {
    return null;
  }
}

function saveProgress(progress) {
  try {
    window.localStorage.setItem(progressKey, JSON.stringify(progress));
  } catch {
    // Not saved; the game goes on, and progress lasts as long as the page.
  }
}

// Every level is drawn with WebGL. If the browser can't give the page a
// WebGL context (turned off, or blocked by the graphics driver), show the
// plain message in index.html instead of a game with a blank board.
function canDrawWebGL() {
  try {
    const canvas = document.createElement("canvas");
    const gl = canvas.getContext("webgl") || canvas.getContext("experimental-webgl");
    // Give the test context back: browsers allow only a few at once.
    gl?.getExtension("WEBGL_lose_context")?.loseContext();
    return Boolean(gl);
  } catch {
    return false;
  }
}

if (canDrawWebGL()) {
  startGame();
} else {
  document.getElementById("app").remove();
  document.getElementById("no-webgl").hidden = false;
}

function startGame() {
  // The window's size (the game follows later resizes itself), the screen's
  // pixel ratio, and the saved progress, read once at the start.
  const app = Elm.Main.init({
    node: document.getElementById("app"),
    flags: {
      testLevel,
      window: { width: window.innerWidth, height: window.innerHeight },
      pixelRatio: window.devicePixelRatio || 1,
      savedProgress: loadProgress(),
      seed,
      // The frame-time button: shown on the dev server only (the owner's
      // choice; the F key works everywhere).
      devControls: import.meta.env.DEV,
    },
  });

  // The game's first port (hard rule 5; the owner approved it in Phase 9):
  // it sends the progress (won levels and best results) whenever it changes.
  app.ports.saveProgress.subscribe(saveProgress);

  // Rastro, the owner's observability tool: the page's clicks, including
  // where on the board, and the game's own events from the telemetry port.
  // It records in two places:
  // - on the dev server, when VITE_RASTRO_DIR names a rastro checkout (README,
  //   "Seeing how the game is played"); a production build drops this branch;
  // - on the hosted game, unless the player opted out (recording.js). Any
  //   other copy, CI's and tools/browser's included, records nothing.
  if (import.meta.env.DEV && import.meta.env.VITE_RASTRO_DIR) {
    connectRastro(
      app,
      () => import(/* @vite-ignore */ `/@fs${import.meta.env.VITE_RASTRO_DIR}/packages/elm/dist/index.js`),
      import.meta.env.VITE_RASTRO_ENDPOINT || "http://localhost:4318/v1/logs",
    );
  } else if (shouldRecord()) {
    const recording = connectRastro(app, () => import("./vendor/rastro-elm.js"), collector);
    // Opted out in another tab: stop here too, and let the level go on.
    window.addEventListener("storage", async () => {
      if (shouldRecord()) return;
      const stop = await recording;
      stop?.();
      forgetVisit();
      // Rastro saves the number once more as the page goes away.
      window.addEventListener("pagehide", forgetVisit);
    });
    // Back from privacy.html can bring this page back as it was, still
    // recording. If the player has just opted out, load it afresh.
    window.addEventListener("pageshow", (event) => {
      if (event.persisted && !shouldRecord()) window.location.reload();
    });
  }
}

/** Resolves to a function that stops recording, or to nothing if it never started. */
async function connectRastro(app, load, endpoint) {
  try {
    const { connectPort, otlpExporter, start } = await load();
    // "session": a reload is the same visit, and no lasting id is kept for the
    // player (the owner's choice; public/privacy.html says so).
    const rastro = start({ app: "forlorn-hope", persist: "session", exporter: otlpExporter({ endpoint }) });
    const disconnect = connectPort(app.ports.telemetry, rastro);
    // Without the query, which holds the key.
    console.info(`[forlorn-hope] Rastro is recording this session (${rastro.sessionId}) to ${endpoint.split("?")[0]}.`);
    return () => {
      disconnect();
      rastro.stop();
    };
  } catch (error) {
    // A wrong path, an unbuilt checkout or no network: the game goes on.
    console.warn("[forlorn-hope] Rastro did not start:", error);
  }
}
