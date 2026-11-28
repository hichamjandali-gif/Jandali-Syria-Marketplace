const fs = require('node:fs');
const http = require('node:http');
const path = require('node:path');
const { chromium } = require('playwright');

const root = path.resolve(__dirname, '..');
const mapHtml = fs.readFileSync(path.join(root, 'map.html'), 'utf8');
const leafletJs = fs.readFileSync(path.join(root, 'html_wrapper/assets/vendor/leaflet.js'), 'utf8');
const leafletCss = fs.readFileSync(path.join(root, 'html_wrapper/assets/vendor/leaflet.css'), 'utf8');

const jsBase64 = Buffer.from(leafletJs, 'utf8').toString('base64');
const cssBase64 = Buffer.from(leafletCss, 'utf8').toString('base64');

const harnessHtml = `<!doctype html>
<html>
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body,iframe{width:100%;height:100%;margin:0;border:0}</style></head>
<body>
<iframe id="mapFrame" title="Local Leaflet test map" src="/map.html?lat=33.5138&lon=36.2765&radius=25"></iframe>
<script>
(function () {
  const leafletJs = decodeURIComponent(Array.prototype.map.call(atob('${jsBase64}'), function (c) {
    return '%' + ('00' + c.charCodeAt(0).toString(16)).slice(-2);
  }).join(''));
  const leafletCss = decodeURIComponent(Array.prototype.map.call(atob('${cssBase64}'), function (c) {
    return '%' + ('00' + c.charCodeAt(0).toString(16)).slice(-2);
  }).join(''));

  function inject(frame) {
    try {
      if (!frame || !frame.src || frame.src.indexOf('/map.html') === -1) return;
      const doc = frame.contentDocument;
      if (!doc || !doc.head || !doc.documentElement) return;
      if (doc.documentElement.dataset.jandaliLeafletInjected === '1') return;
      const style = doc.createElement('style');
      style.textContent = leafletCss;
      doc.head.appendChild(style);
      const script = doc.createElement('script');
      script.textContent = leafletJs;
      doc.head.appendChild(script);
      if (!frame.contentWindow.L) throw new Error('Leaflet did not initialize');
      doc.documentElement.dataset.jandaliLeafletInjected = '1';
      frame.contentWindow.dispatchEvent(new frame.contentWindow.Event('jandali-leaflet-ready'));
    } catch (error) {
      document.body.dataset.injectError = String(error);
    }
  }

  const frame = document.getElementById('mapFrame');
  frame.addEventListener('load', function () { inject(frame); });
  if (frame.contentDocument && frame.contentDocument.readyState === 'complete') inject(frame);
})();
</script>
</body></html>`;

async function main() {
  const server = http.createServer((request, response) => {
    if (request.url && request.url.startsWith('/map.html')) {
      response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
      response.end(mapHtml);
      return;
    }
    response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
    response.end(harnessHtml);
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  const browser = await chromium.launch({ headless: true, args: ['--no-sandbox'] });

  try {
    const page = await browser.newPage();
    // Simulate weak/offline tile access. Leaflet and the blue vector radius must still render.
    await page.route('https://tile.openstreetmap.org/**', (route) => route.abort());
    await page.goto(`http://127.0.0.1:${address.port}/?jandaliNativeApp=1`, { waitUntil: 'domcontentloaded' });

    await page.waitForFunction(() => {
      const frame = document.getElementById('mapFrame');
      const doc = frame && frame.contentDocument;
      return !!(doc && frame.contentWindow.L &&
        doc.querySelector('#map .leaflet-overlay-pane path[stroke="#1677ff"]'));
    }, null, { timeout: 20000 });

    const result = await page.evaluate(() => {
      const frame = document.getElementById('mapFrame');
      const doc = frame.contentDocument;
      const bluePaths = Array.from(doc.querySelectorAll('#map .leaflet-overlay-pane path'))
        .filter((node) => node.getAttribute('stroke') === '#1677ff');
      const blueCenter = Array.from(doc.querySelectorAll('#map .leaflet-overlay-pane path'))
        .some((node) => node.getAttribute('fill') === '#1677ff');
      return {
        leafletLoaded: !!frame.contentWindow.L,
        blueRadiusVisible: bluePaths.length > 0,
        blueCenterVisible: blueCenter,
        blueVectorPaths: bluePaths.length
      };
    });

    if (!result.leafletLoaded || !result.blueRadiusVisible || !result.blueCenterVisible) {
      throw new Error('Map render assertion failed: ' + JSON.stringify(result));
    }
    process.stdout.write('PASS: native mode rendered bundled Leaflet and the blue radius while map tiles were blocked. ' +
      JSON.stringify(result) + '\\n');

    // Ordinary GitHub Pages/browser mode must still load Leaflet through its CDN fallback.
    const browserPage = await browser.newPage();
    await browserPage.route('https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.js', route =>
      route.fulfill({ status: 200, contentType: 'application/javascript', body: leafletJs }));
    await browserPage.route('https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.css', route =>
      route.fulfill({ status: 200, contentType: 'text/css', body: leafletCss }));
    await browserPage.route('https://tile.openstreetmap.org/**', route => route.abort());
    await browserPage.goto(`http://127.0.0.1:${address.port}/`, { waitUntil: 'domcontentloaded' });
    await browserPage.waitForFunction(() => {
      const frame = document.getElementById('mapFrame');
      return !!(frame && frame.contentWindow.L &&
        frame.contentDocument.querySelector('#map .leaflet-overlay-pane path[stroke="#1677ff"]'));
    }, null, { timeout: 20000 });
    const browserResult = await browserPage.evaluate(() => {
      const frame = document.getElementById('mapFrame');
      return {
        leafletLoaded: !!frame.contentWindow.L,
        blueRadiusVisible: Array.from(frame.contentDocument.querySelectorAll('#map .leaflet-overlay-pane path'))
          .some(node => node.getAttribute('stroke') === '#1677ff')
      };
    });
    if (!browserResult.leafletLoaded || !browserResult.blueRadiusVisible) {
      throw new Error('Browser fallback render assertion failed: ' + JSON.stringify(browserResult));
    }
    process.stdout.write('PASS: browser mode retained its CDN fallback. ' + JSON.stringify(browserResult) + '\\n');
    await browserPage.close();
  } finally {
    await browser.close();
    await new Promise((resolve) => server.close(resolve));
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
