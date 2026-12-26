// Plays the campaign from the start: wins The Approach with 10 footmen, then
// follows "Next level: Two Roads" and plays its par army (window.parArmies,
// which drive.mjs sets from par-armies.json). Returns at once; a timer in the
// page moves on to Two Roads when The Approach is won. Let drive.mjs wait
// about 75 s; the HUD should then show Two Roads won.
(async () => {
  const button = (label) =>
    [...document.querySelectorAll("button")].find((b) => b.textContent.trim() === label);
  const click = (label) => button(label).click();
  // Elm redraws on the next animation frame, so wait one after a click that
  // changes the screen before looking for the new buttons.
  const nextFrame = () => new Promise((resolve) => requestAnimationFrame(() => setTimeout(resolve, 0)));

  click("The Approach");
  await nextFrame();
  for (let i = 0; i < 10; i++) click("Deploy to Road lane");
  click("Show frame time (F)");
  click("Start assault");

  // Give up after 60 s, so a run where The Approach isn't won doesn't
  // leave the timer polling forever.
  const startedAt = Date.now();
  const waitForNextLevel = setInterval(async () => {
    if (Date.now() - startedAt > 60000) clearInterval(waitForNextLevel);
    if (!button("Next level: Two Roads")) return;
    clearInterval(waitForNextLevel);
    click("Next level: Two Roads");
    await nextFrame();
    for (const [unit, lane, count] of window.parArmies.find((level) => level.name === "Two Roads").orders) {
      [...document.querySelectorAll("button")].find((b) => b.textContent.trim().startsWith(`${unit} (cost`)).click();
      for (let i = 0; i < count; i++) click(`Deploy to ${lane} lane`);
    }
    click("Start assault");
  }, 250);
  return "The Approach started; Two Roads follows when it is won";
})()
