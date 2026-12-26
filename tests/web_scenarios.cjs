const fold = async ({ page, wait }, n) => {
  const P = a => [705 - 151 * Math.sin(a), 346 + 125 * Math.cos(a)];
  for (let k = 0; k < n; k++) {
    await page.mouse.move(...P(0)); await page.mouse.down();
    for (let i = 0; i <= 40; i++) { await page.mouse.move(...P(i / 40 * 2 * Math.PI * 0.96)); await wait(16); }
    await page.mouse.up(); await wait(550);
  }
};
exports.fold = async (t) => {
  const { page, wait, shot, hold, fps } = t;
  await page.keyboard.press('F3'); await wait(300);
  console.log('shop view:', await fps()); await shot(1);
  await hold('d', 330); await page.keyboard.press('e'); await wait(700);
  await fold(t, 2); await shot(2); await fold(t, 3); await shot(3);
  console.log('close-up:', await fps());
  await page.keyboard.press('q'); await wait(700); await shot(4);
};
exports.tea = async (t) => {
  const { page, wait, shot, fps } = t;
  await page.keyboard.press('F3');
  await page.keyboard.down('w'); await page.keyboard.down('a'); await wait(1250);
  await page.keyboard.up('w'); await page.keyboard.up('a'); await wait(200); await shot(1);
  await page.keyboard.press('e'); await wait(800);
  const at = async (x, y, ms = 60) => { await page.mouse.move(x, y); await page.mouse.down(); await wait(ms); await page.mouse.up(); await wait(110); };
  await at(413, 267, 1500); await at(547, 220, 1550);
  for (let i = 0; i < 3; i++) await at(1049, 210);
  for (let i = 0; i < 6; i++) await at(1183, 275);
  for (let i = 0; i < 3; i++) await at(798, 520);
  await wait(3000); await shot(2);
  console.log('boiling close-up:', await fps());
  await page.mouse.move(1083, 425); await page.mouse.down(); await wait(1000); await shot(3); await page.mouse.up();
  await page.keyboard.press('Escape'); await wait(400); await shot(4);
};
