// Plays the whole campaign from the start through the HUD, each level with
// its par army (the one tests/Game/ParArmyTest.elm says should win), and
// follows "Next level" after each victory. Returns at once; a timer in the
// page does the rest. Progress is kept in window.campaignLog, which ends in
// "campaign won" or "stuck on <level>". Let drive.mjs wait about 4.5
// minutes, 270000 ms (the GPU run took 235 s for thirteen levels; software rendering may
// need longer); the HUD should then show the last level won.
//
// When a level is added, add its par army here, in campaign order.
(() => {
  const levels = [
    { name: "The Approach", orders: [["Footman", "Road", 10]] },
    { name: "Two Roads", orders: [["Ram", "North", 6], ["Footman", "North", 2]] },
    { name: "The Long Way", orders: [["Footman", "Long", 20]] },
    { name: "Kill Zone", orders: [["Ram", "North", 1], ["Ram", "South", 1], ["Ram", "North", 1], ["Ram", "South", 1], ["Ram", "North", 1], ["Ram", "South", 1], ["Ram", "North", 1], ["Ram", "South", 1]] },
    { name: "The Gatehouse", orders: [["Ram", "Gated", 6], ["Footman", "Gated", 2]] },
    { name: "Drawing Fire", orders: [["Footman", "Road", 10], ["Scout", "Road", 10]] },
    { name: "Shield Wall", orders: [["Ram", "Gated", 4], ["Shieldbearer", "Gated", 4], ["Footman", "Gated", 4]] },
    { name: "Sappers' Road", orders: [["Sapper", "Road", 4], ["Footman", "Road", 10]] },
    { name: "Out of Reach", orders: [["Catapult", "Road", 3], ["Footman", "Road", 11]] },
    { name: "Heavy Bolts", orders: [["Footman", "Road", 20]] },
    { name: "Boiling Oil", orders: [["Ram", "Gated", 5], ["Footman", "Gated", 5]] },
    { name: "Tar Road", orders: [["Sapper", "Road", 4], ["Footman", "Road", 10]] },
    { name: "The Lookout", orders: [["Sapper", "Road", 3], ["Footman", "Road", 12]] },
  ];

  const buttons = () => [...document.querySelectorAll("button")];
  const exact = (label) => buttons().find((b) => b.textContent.trim() === label);
  const startingWith = (prefix) => buttons().find((b) => b.textContent.trim().startsWith(prefix));
  const log = (line) => window.campaignLog.push(`${Math.round((Date.now() - startedAt) / 1000)}s ${line}`);

  const play = (level) => {
    for (const [unit, lane, count] of level.orders) {
      // Unit buttons read "Footman (cost 10)".
      startingWith(`${unit} (cost`).click();
      for (let i = 0; i < count; i++) exact(`Deploy to ${lane} lane`).click();
    }
    exact("Start assault").click();
    log(`playing ${level.name}`);
  };

  const startedAt = Date.now();
  window.campaignLog = [];
  let current = 0;
  let started = false;

  exact(levels[0].name).click();
  const tick = setInterval(() => {
    if (Date.now() - startedAt > 15 * 60 * 1000) {
      log(`stuck on ${levels[current].name}`);
      clearInterval(tick);
      return;
    }
    if (!started) {
      if (!exact("Start assault")) return;
      play(levels[current]);
      started = true;
      return;
    }
    const text = document.body.textContent;
    if (text.includes("Defeat") || text.includes("Your units are spent")) {
      log(`stuck on ${levels[current].name}`);
      clearInterval(tick);
      return;
    }
    if (!text.includes("Victory!")) return;
    log(`won ${levels[current].name}`);
    current += 1;
    if (current === levels.length) {
      log("campaign won");
      clearInterval(tick);
      return;
    }
    const next = exact(`Next level: ${levels[current].name}`);
    if (!next) {
      log(`no "Next level: ${levels[current].name}" button`);
      clearInterval(tick);
      return;
    }
    next.click();
    started = false;
  }, 250);
  return "campaign started";
})()
