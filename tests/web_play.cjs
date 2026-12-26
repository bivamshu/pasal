// Plays the browser build with real input. Usage: node tests/web_play.cjs <playwright-core path> [scenario] [extra chrome flags]
const { chromium } = require(process.argv[2]);
const scenario = process.argv[3] || 'fold', flags = process.argv.slice(4);
setTimeout(() => { console.log('TIMEOUT'); process.exit(2); }, 55000);
(async () => {
  const b = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist', '--use-angle=d3d11', ...flags] });
  const page = await b.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('console', m => { if (!/Godot Engine|Build config/.test(m.text())) console.log('[page]', m.text()); });
  page.on('pageerror', e => console.log('[pageerror]', e.message));
  const wait = ms => page.waitForTimeout(ms);
  const shot = n => page.screenshot({ path: `shots/w_${scenario}_${n}.png` });
  const hold = async (k, ms) => { await page.keyboard.down(k); await wait(ms); await page.keyboard.up(k); await wait(120); };
  const fps = () => page.evaluate(() => new Promise(r => { let n = 0, t0 = performance.now(), last = t0, worst = 0; const f = t => { n++; worst = Math.max(worst, t - last); last = t; t - t0 < 2000 ? requestAnimationFrame(f) : r(`${(n / 2).toFixed(0)} fps, worst frame ${worst.toFixed(0)} ms`); }; requestAnimationFrame(f); }));
  const t0 = Date.now();
  await page.goto('http://127.0.0.1:8060/');
  console.log('gpu:', await page.evaluate(() => { const g = document.createElement('canvas').getContext('webgl2'); const e = g.getExtension('WEBGL_debug_renderer_info'); return g.getParameter(e.UNMASKED_RENDERER_WEBGL); }));
  await page.waitForFunction(() => { const s = document.getElementById('status'); return !s || getComputedStyle(s).visibility === 'hidden' || getComputedStyle(s).display === 'none'; }, null, { timeout: 30000 });
  console.log('loaded in', Date.now() - t0, 'ms'); await wait(800);
  await page.mouse.click(641, 508); await wait(500);
  await require('./web_scenarios.cjs')[scenario]({ page, wait, shot, hold, fps });
  await b.close(); process.exit(0);
})().catch(e => { console.log('ERR', e.message); process.exit(1); });
