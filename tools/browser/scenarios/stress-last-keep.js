// 200 rams, all rallied, among The Last Keep's 23 towers, and 32 more held
// at the three entries. Only meaningful
// with the settings stress.sh applies in its last-keep mode.
(async () => {
  const starting = (text) => [...document.querySelectorAll("button")].find((b) => b.textContent.trim().startsWith(text));
  const nextFrame = () => new Promise((resolve) => requestAnimationFrame(() => setTimeout(resolve, 0)));
  starting("The Last Keep").click();
  await nextFrame();
  starting("Ram (cost").click();
  await nextFrame();
  for (let i = 0; i < 200; i++) starting(`Deploy to ${["West", "South", "East"][i % 3]} lane`).click();
  starting("Start assault").click();
  starting("Show frame time").click();
  await nextFrame();
  if (window.speedUp) starting("Speed up").click();
  // Once every ram is on the field, rally them all: aim, and click
  // mid-board. The frames must be read within the rally's 4 s.
  for (let i = 0; i < 100 && !document.querySelector(".hud").innerText.includes(" on the field, 0 waiting"); i++) {
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  // More rams gather outside, on every road.
  while ([...document.querySelectorAll("button")].some((b) => b.textContent === "Hold")) {
    [...document.querySelectorAll("button")].find((b) => b.textContent === "Hold").click();
    await nextFrame();
  }
  for (let i = 0; i < 32; i++) starting(`Deploy to ${["West", "South", "East"][i % 3]} lane`).click();
  await nextFrame();
  starting("Rally (cost").click();
  await nextFrame();
  const canvas = document.querySelector(".board canvas");
  const r = canvas.getBoundingClientRect();
  canvas.dispatchEvent(new MouseEvent("click", { clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, bubbles: true }));
  await nextFrame();
  return `200 rams ordered, ${document.querySelector(".hud").innerText.match(/(\d+) held/)?.[1] ?? "none"} more held; the command button reads "${starting("Rally").textContent.trim()}"`;
})()
