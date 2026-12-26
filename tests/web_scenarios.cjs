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
exports.save = async (t) => {
  const { page, wait, shot, fps } = t;
  await page.keyboard.press('b'); await wait(900);
  for (const [x, y] of [[1115, 272], [628, 175], [861, 548]]) { await page.mouse.move(x, y); await page.mouse.down(); await wait(90); await page.mouse.up(); await wait(500); }
  await page.mouse.move(700, 480); await wait(200); await shot(1);
  await page.mouse.click(700, 480); await wait(300);
  await page.keyboard.press('b'); await wait(300);
  await page.keyboard.press('F3'); await wait(300);
  console.log('furnished shop:', await fps());
  await page.keyboard.press('n'); await wait(400); await shot(2);
  await wait(1500); // the browser writes its storage in the background
  await page.reload(); await wait(6000); await shot(3);
  await page.keyboard.press('Enter'); await wait(1200); await shot(4);
};
exports.file = async (t) => {
  const { page, wait, shot } = t;
  const button = async (y) => { await page.mouse.move(640, y); await wait(120); await page.mouse.down(); await wait(120); await page.mouse.up(); };
  await page.keyboard.press('Escape'); await wait(500); await shot(1);
  const [d] = await Promise.all([page.waitForEvent('download', { timeout: 6000 }), (async () => { for (const y of [470, 485, 500, 515]) { await button(y); await wait(150); } })()]);
  const path = 'shots/pasal-save.json'; await d.saveAs(path);
  const save = JSON.parse(require('fs').readFileSync(path)); console.log('downloaded save: day', save.day, 'cash', save.cash);
  save.cash = 4321; save.day = 3; require('fs').writeFileSync(path, JSON.stringify(save));
  await page.reload(); await wait(12000); await shot(3);
  const [c] = await Promise.all([page.waitForEvent('filechooser', { timeout: 6000 }), button(543)]);
  await c.setFiles(path); await wait(1500); await shot(2);
};
exports.pick = async (t) => {
  const { page, wait } = t;
  await page.reload(); await wait(9000);
  await page.evaluate(() => { const c = HTMLInputElement.prototype.click; HTMLInputElement.prototype.click = function () { console.log('input click, active:', navigator.userActivation.isActive); return c.call(this); }; });
  page.on('filechooser', () => console.log('CHOOSER OPENED'));
  await page.mouse.move(640, 543); await wait(200);
  await page.mouse.down(); await wait(120); await page.mouse.up(); await wait(1500);
  console.log('callback set:', await page.evaluate(() => typeof window.pasalPicked));
  await page.screenshot({ path: 'shots/w_pick.png' });
};

const putter = (page) => {
  const put = async (file) => page.evaluate(async (text) => {
    const db = await new Promise((r, j) => { const q = indexedDB.open('/userfs'); q.onsuccess = () => r(q.result); q.onerror = j; });
    const store = db.transaction('FILE_DATA', 'readwrite').objectStore('FILE_DATA');
    const keys = await new Promise(r => { const q = store.getAllKeys(); q.onsuccess = () => r(q.result); });
    const key = keys.find(k => k.endsWith('pasal_save.json')); if (!key) return 'no save among ' + keys;
    store.put({ timestamp: new Date(), mode: 33206, contents: new TextEncoder().encode(text) }, key);
    return new Promise(r => { store.transaction.oncomplete = () => r('stored ' + key); });
  }, require('fs').readFileSync(file, 'utf8'));
  return put;
};

// Loads a prepared day 9 shop through the browser's own storage, then looks around and cooks.
exports.late = async (t) => {
  const { page, wait, shot, fps } = t;
  await wait(1500); console.log(await putter(page)('shots/late.json'));
  await page.reload(); await page.waitForFunction(() => { const s = document.getElementById('status'); return !s || getComputedStyle(s).visibility === 'hidden' || getComputedStyle(s).display === 'none'; }, null, { timeout: 30000 });
  await wait(1200); await shot(1);
  await page.keyboard.press('Enter'); await wait(1000); await page.keyboard.press('F3'); await wait(300);
  console.log('day 9 shop:', await fps()); await shot(2);
  await page.keyboard.press('m'); await wait(400); await shot(3); await page.keyboard.press('q'); await wait(300);
  const hold = t.hold; await hold('d', 500); await hold('s', 150);
  await page.keyboard.down('d'); await wait(700); await page.keyboard.up('d'); await wait(200); await shot(4);
};

// The biggest shop: opens the furniture shop, then a busy day with staff, football and pool.
exports.bar = async (t) => {
  const { page, wait, shot, fps, hold } = t;
  await wait(1500); console.log(await putter(page)('shots/bar.json'));
  await page.reload(); await page.waitForFunction(() => { const s = document.getElementById('status'); return !s || getComputedStyle(s).visibility === 'hidden' || getComputedStyle(s).display === 'none'; }, null, { timeout: 30000 });
  await wait(1200); await page.keyboard.press('Enter'); await wait(800); await page.keyboard.press('F3'); await wait(300);
  console.log('before opening:', await fps());
  await page.keyboard.press('f'); await wait(200); console.log('furniture shop:', await fps()); await shot(1);
  await page.keyboard.press('q'); await wait(300);
  await hold('s', 1230); await hold('a', 410); await page.keyboard.press('e'); await wait(11000);
  console.log('open:', await fps()); await shot(2);
  await wait(6000); console.log('busy:', await fps()); await shot(3);
};
