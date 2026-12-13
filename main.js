import { Elm } from "./src/Main.elm";

// For test runs only: on the dev server, ?level=<name> starts that level at
// once (tools/browser/levels.mjs uses it). A production build passes null.
const testLevel = import.meta.env.DEV ? new URLSearchParams(window.location.search).get("level") : null;

// The window's size (the game follows later resizes itself) and the
// screen's pixel ratio, so the board fills the window and draws sharply on
// high-DPI screens. No ports: these are read once, at the start.
Elm.Main.init({
  node: document.getElementById("app"),
  flags: {
    testLevel,
    window: { width: window.innerWidth, height: window.innerHeight },
    pixelRatio: window.devicePixelRatio || 1,
  },
});
