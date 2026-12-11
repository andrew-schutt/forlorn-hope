import { Elm } from "./src/Main.elm";

// For test runs only: on the dev server, ?level=<name> starts that level at
// once (tools/browser/levels.mjs uses it). A production build passes null.
const testLevel = import.meta.env.DEV ? new URLSearchParams(window.location.search).get("level") : null;

Elm.Main.init({ node: document.getElementById("app"), flags: testLevel });
