// Plays the whole campaign from the start through the HUD, each level with
// its par army (the one tests/Game/ParArmyTest.elm says should win), and
// follows "Next level" after each victory. Returns at once; a timer in the
// page does the rest. Progress is kept in window.campaignLog, which ends in
// "campaign won" or "stuck on <level>". Let drive.mjs wait about 5.5
// minutes, 330000 ms (the GPU run took 278 s for fifteen levels; software rendering may
// need longer); the HUD should then show the last level won. On a level with
// waves, each later wave's orders come from the level's "waves".
//
// When a level is added, add its par army to tools/browser/par-armies.json,
// in campaign order.
(() => {
  // The par armies, in campaign order, from tools/browser/par-armies.json
  // (drive.mjs sets window.parArmies before running a scenario).
  const levels = window.parArmies || [];
  if (!levels.length) return "no window.parArmies: run this through drive.mjs";

  const buttons = () => [...document.querySelectorAll("button")];
  const exact = (label) => buttons().find((b) => b.textContent.trim() === label);
  const startingWith = (prefix) => buttons().find((b) => b.textContent.trim().startsWith(prefix));
  const log = (line) => window.campaignLog.push(`${Math.round((Date.now() - startedAt) / 1000)}s ${line}`);

  const order = (orders) => {
    for (const [unit, lane, count] of orders) {
      // Unit buttons read "Footman (cost 10)", or "Ram (cost 30, 4 left)"
      // for a unit the level limits.
      startingWith(`${unit} (cost`).click();
      for (let i = 0; i < count; i++) exact(`Deploy to ${lane} lane`).click();
    }
  };

  const play = (level) => {
    order(level.orders);
    exact("Start assault").click();
    log(`playing ${level.name}`);
  };

  // At a break between waves ("Wave N is over ..."), order the level's
  // next wave (its "waves" in par-armies.json) and start it.
  const nextWave = (level) => {
    const button = startingWith("Start wave ");
    if (!button) return;
    const wave = Number(button.textContent.trim().slice("Start wave ".length));
    order((level.waves || [])[wave - 2] || []);
    button.click();
    log(`wave ${wave} of ${level.name}`);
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
    if (/Wave \d+ is over/.test(text)) {
      nextWave(levels[current]);
      return;
    }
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
