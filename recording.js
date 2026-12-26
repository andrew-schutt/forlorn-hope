// Recording the hosted game, for the owner's own play (README, "Recording
// the hosted game"). The game records only when its address ends in
// #rastro=<key>, which nothing in the game links to.

// The key follows the #, so browsers never send it to the site's host.
// The collector checks it; a wrong one is refused there.
const collector = "https://rastro-37b523.fly.dev/v1/logs";

/** Where to send events, or null (don't record) without a key in the address. */
export function recordingEndpoint(hash) {
  const key = new URLSearchParams(hash.replace(/^#/, "")).get("rastro");
  return key ? `${collector}?key=${encodeURIComponent(key)}` : null;
}
