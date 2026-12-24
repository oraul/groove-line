// Opens the exported web build in headless Chromium at phone size and saves a screenshot.
// Usage: node tools/webshot.cjs <url> <out.png> [wait ms]
const { chromium } = require('playwright');
(async () => {
  const [url, out, wait] = process.argv.slice(2);
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true });
  const logs = [];
  page.on('console', (m) => logs.push(m.type() + ': ' + m.text()));
  page.on('pageerror', (e) => logs.push('pageerror: ' + e.message));
  await page.goto(url);
  await page.waitForTimeout(Number(wait ?? 8000));
  await page.screenshot({ path: out });
  console.log(logs.filter((l) => !l.startsWith('log')).slice(0, 20).join('\n') || 'no warnings or errors');
  await browser.close();
})();
