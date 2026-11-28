const fs = require('node:fs');
const http = require('node:http');
const path = require('node:path');
const { chromium } = require('playwright');

const root = path.resolve(__dirname, '..');
const mapHtml = fs.readFileSync(path.join(root, 'map.html'), 'utf8');
const leafletJs = fs.readFileSync(path.join(root, 'html_wrapper/assets/vendor/leaflet.js'), 'utf8');
const leafletCss = fs.readFileSync(path.join(root, 'html_wrapper/assets/vendor/leaflet.css'), 'utf8');

async function runCase(browser, port, failPrimary) {
  const page = await browser.newPage();
  const requested = [];
  await page.route('https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.js', async route => {
    requested.push('jsdelivr-js');
    if (failPrimary) return route.abort();
    return route.fulfill({ status: 200, contentType: 'application/javascript', body: leafletJs });
  });
  await page.route('https://unpkg.com/leaflet@1.9.4/dist/leaflet.js', async route => {
    requested.push('unpkg-js');
    return route.fulfill({ status: 200, contentType: 'application/javascript', body: leafletJs });
  });
  await page.route('https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.css', route =>
    route.fulfill({ status: 200, contentType: 'text/css', body: leafletCss }));
  await page.route('https://unpkg.com/leaflet@1.9.4/dist/leaflet.css', route =>
    route.fulfill({ status: 200, contentType: 'text/css', body: leafletCss }));
  await page.route('https://tile.openstreetmap.org/**', route => route.abort());

  await page.goto(`http://127.0.0.1:${port}/map.html?lat=33.5138&lon=36.2765&radius=25`, {
    waitUntil: 'domcontentloaded'
  });
  await page.waitForFunction(() => {
    const paths = Array.from(document.querySelectorAll('#map .leaflet-overlay-pane path'));
    return !!window.L && paths.some(node => node.getAttribute('stroke') === '#1677ff') &&
      paths.some(node => node.getAttribute('fill') === '#1677ff');
  }, null, { timeout: 15000 });

  const result = await page.evaluate(() => ({
    leafletLoaded: !!window.L,
    blueRadiusVisible: Array.from(document.querySelectorAll('#map .leaflet-overlay-pane path'))
      .some(node => node.getAttribute('stroke') === '#1677ff'),
    blueCenterVisible: Array.from(document.querySelectorAll('#map .leaflet-overlay-pane path'))
      .some(node => node.getAttribute('fill') === '#1677ff'),
    radiusKm: new URLSearchParams(location.search).get('radius')
  }));
  await page.close();

  if (!result.leafletLoaded || !result.blueRadiusVisible || !result.blueCenterVisible ||
      (failPrimary && !requested.includes('unpkg-js')) ||
      (!failPrimary && requested.includes('unpkg-js'))) {
    throw new Error('Map test failed: ' + JSON.stringify({ result, requested, failPrimary }));
  }
  return { ...result, requested, failPrimary };
}

async function main() {
  const server = http.createServer((request, response) => {
    response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
    response.end(mapHtml);
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  const browser = await chromium.launch({ headless: true, args: ['--no-sandbox'] });
  try {
    const primary = await runCase(browser, port, false);
    const fallback = await runCase(browser, port, true);
    process.stdout.write('PASS: Leaflet loads directly from jsDelivr; unpkg fallback works; blue 1-25 km radius and center render. ' +
      JSON.stringify({ primary, fallback }) + '\\n');
  } finally {
    await browser.close();
    await new Promise(resolve => server.close(resolve));
  }
}
main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
