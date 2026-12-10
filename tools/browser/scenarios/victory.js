// The known winning army: 6 rams and 2 footmen, all on the South lane.
// Starts the assault and returns at once; let drive.mjs wait ~50 s.
(async () => {
  const click = (label) =>
    [...document.querySelectorAll("button")].find((b) => b.textContent.trim() === label).click();
  // The app opens on the list of levels. Elm redraws on the next animation
  // frame, so wait one before looking for the level's buttons.
  click("Two Roads");
  await new Promise((resolve) => requestAnimationFrame(() => setTimeout(resolve, 0)));
  click("Ram (cost 30)");
  for (let i = 0; i < 6; i++) click("Deploy to South lane");
  click("Footman (cost 10)");
  click("Deploy to South lane");
  click("Deploy to South lane");
  click("Show frame time (F)");
  click("Start assault");
  return "assault started";
})()
