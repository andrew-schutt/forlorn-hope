import { Elm } from "./src/Main.elm";

// For test runs only: on the dev server, ?level=<name> starts that level at
// once (tools/browser/levels.mjs uses it). A production build passes null.
const testLevel = import.meta.env.DEV ? new URLSearchParams(window.location.search).get("level") : null;

// Saved progress (the won levels' names; src/SavedProgress.elm has the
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

// The window's size (the game follows later resizes itself), the screen's
// pixel ratio, and the saved progress, read once at the start.
const app = Elm.Main.init({
  node: document.getElementById("app"),
  flags: {
    testLevel,
    window: { width: window.innerWidth, height: window.innerHeight },
    pixelRatio: window.devicePixelRatio || 1,
    savedProgress: loadProgress(),
    // The frame-time button: shown on the dev server only (the owner's
    // choice; the F key works everywhere).
    devControls: import.meta.env.DEV,
  },
});

// The game's one port (hard rule 5; the owner approved it in Phase 9): it
// sends the progress whenever the won levels change.
app.ports.saveProgress.subscribe(saveProgress);
