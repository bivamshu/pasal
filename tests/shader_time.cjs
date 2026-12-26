// Lists the slowest shader programs on a first visit. Usage: node tests/shader_time.cjs <playwright-core> <url>
const { chromium } = require(process.argv[2]);
setTimeout(() => { console.log('TIMEOUT'); process.exit(2); }, 55000);
(async () => {
  const b = await chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist', '--use-angle=d3d11'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  await p.addInitScript(() => {
    window.__p = []; const P = WebGL2RenderingContext.prototype, src = new WeakMap(), att = new WeakMap();
    const wrap = (k, f) => { const o = P[k]; P[k] = function (...a) { return f.call(this, o, a); }; };
    wrap('shaderSource', function (o, a) { src.set(a[0], a[1]); return o.apply(this, a); });
    wrap('attachShader', function (o, a) { (att.get(a[0]) || att.set(a[0], []).get(a[0])).push(src.get(a[1])); return o.apply(this, a); });
    wrap('getProgramParameter', function (o, a) {
      const t = performance.now(), r = o.apply(this, a), ms = performance.now() - t;
      if (a[1] === this.LINK_STATUS) {
        const s = (att.get(a[0]) || [''])[0];
        const defs = [...s.slice(0, 6000).matchAll(/^#define (\w+)\s*$/gm)].map(m => m[1]);
        window.__p.push({ at: Math.round(t), ms: Math.round(ms), len: s.length, defs: defs.slice(0, 22).join(' ') });
      }
      return r;
    });
  });
  await p.goto(process.argv[3], { waitUntil: 'commit' });
  while (await p.evaluate(() => !!document.getElementById('status') && getComputedStyle(document.getElementById('status')).display !== 'none').catch(() => true)) await p.waitForTimeout(200);
  await p.waitForTimeout(1500);
  const l = await p.evaluate(() => window.__p);
  console.log(l.length, 'programs,', l.reduce((a, x) => a + x.ms, 0), 'ms');
  for (const x of l.sort((a, b) => b.ms - a.ms).slice(0, +process.argv[4] || 10)) console.log(`${x.ms}ms at ${x.at} len ${x.len}: ${x.defs}`);
  await Promise.race([b.close(), new Promise(r => setTimeout(r, 2000))]); process.exit(0);
})();
