// Recording on the hosted game (README, "Recording the hosted game"). What
// is recorded is told to players in public/privacy.html: keep them in step.

// The key is public, since every visitor's browser sends it. It only keeps
// stray traffic out of the collector; reading sessions needs a password.
export const collector = "https://rastro-37b523.fly.dev/v1/logs?key=8d5ba1af53e61096e996d467";

// Only the hosted game records, so a copy, a preview or a test run doesn't.
const hostedOn = "andrew-schutt.com";

/** Set by the button on public/privacy.html, which repeats this name. */
const optOutKey = "forlorn-hope.no-recording";

/** Forget this tab's visit number, which Rastro keeps under this name. */
export function forgetVisit() {
  window.sessionStorage.removeItem("rastro.forlorn-hope.session");
}

export function shouldRecord() {
  if (window.location.hostname !== hostedOn) return false;
  try {
    return window.localStorage.getItem(optOutKey) === null;
  } catch {
    // No storage, so no way to have opted out: don't record.
    return false;
  }
}
