// 200 units for the performance check. Only meaningful with the stress
// settings applied by stress.sh (huge budget, tight spawn spacing, no
// towers); with the real settings the budget runs out after 20 units.
(async () => {
  const click = (label) =>
    [...document.querySelectorAll("button")].find((b) => b.textContent.trim() === label).click();
  // The app opens on the list of levels. Elm redraws on the next animation
  // frame, so wait one before looking for the level's buttons.
  click("Two Roads");
  await new Promise((resolve) => requestAnimationFrame(() => setTimeout(resolve, 0)));
  for (let i = 0; i < 100; i++) {
    click("Deploy to North lane");
    click("Deploy to South lane");
  }
  click("Start assault");
  click("Show frame time (F)");
  if (window.speedUp) {
    // SPEED=2 (drive.mjs): the speed button appears once the assault runs.
    await new Promise((resolve) => requestAnimationFrame(() => setTimeout(resolve, 0)));
    click("Speed up (2×)");
  }
  return "200 units ordered";
})()
