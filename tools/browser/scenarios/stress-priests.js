// 200 war priests on one road, for the priest mode of the performance check
// (stress.sh priests). Only meaningful with the settings stress.sh applies:
// The Gauntlet with a huge budget, one archer left (so some priests are hurt
// and the heal step does its full work), and tight spawn spacing. Phase 6:
// the heal step once took frames to 39 ms (26 fps) here.
(async () => {
  const buttons = () => [...document.querySelectorAll("button")];
  const startingWith = (prefix) => buttons().find((b) => b.textContent.trim().startsWith(prefix));
  const frame = () => new Promise((resolve) => requestAnimationFrame(() => setTimeout(resolve, 0)));
  startingWith("The Gauntlet").click();
  await frame();
  startingWith("War priest (cost").click();
  await frame();
  for (let i = 0; i < 200; i++) startingWith("Deploy to Road").click();
  startingWith("Start assault").click();
  startingWith("Show frame time (F)").click();
  if (window.speedUp) {
    // SPEED=2 (drive.mjs): the speed button appears once the assault runs.
    await frame();
    startingWith("Speed up (2×)").click();
  }
  return "200 priests ordered";
})()
