// Times a first visit and lists slow graphics calls. Usage: node tests/load_time.cjs <playwright-core> <url>
const { chromium } = require(process.argv[2]);
setTimeout(() => { console.log('TIMEOUT'); process.exit(2); }, 55000);
(async () => {
  const b = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist', '--use-angle=d3d11'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  await p.addInitScript(() => {
    window.__gl = {}; const P = WebGL2RenderingContext.prototype;
    for (const k of Object.getOwnPropertyNames(P)) {
      const d = Object.getOwnPropertyDescriptor(P, k); if (typeof d.value !== 'function') continue;
      P[k] = function (...a) { const t = performance.now(); const r = d.value.apply(this, a); const e = performance.now() - t; const s = window.__gl[k] ||= { n: 0, ms: 0 }; s.n++; s.ms += e; return r; };
    }
  });
  const t0 = Date.now(); await p.goto(process.argv[3], { waitUntil: 'commit' });
  while (await p.evaluate(() => !!document.getElementById('status') && getComputedStyle(document.getElementById('status')).display !== 'none').catch(() => true)) await p.waitForTimeout(200);
  console.log('ready after', Date.now() - t0, 'ms'); await p.waitForTimeout(3000);
  console.log(await p.evaluate(() => Object.entries(window.__gl).sort((a, b) => b[1].ms - a[1].ms).slice(0, 7).map(([k, v]) => `${k}: ${v.n} calls, ${v.ms.toFixed(0)} ms`).join('\n')));
  await b.close(); process.exit(0);
})();
