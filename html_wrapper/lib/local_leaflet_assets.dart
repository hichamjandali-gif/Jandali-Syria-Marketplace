import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Injects the pinned Leaflet distribution bundled in this APK into the
/// same-origin map.html iframe. No Leaflet CDN request is made at runtime.
class LocalLeafletAssets {
  static Future<void> install(WebViewController controller) async {
    try {
      final js = await rootBundle.loadString('assets/vendor/leaflet.js');
      final css = await rootBundle.loadString('assets/vendor/leaflet.css');
      final jsBase64 = base64Encode(utf8.encode(js));
      final cssBase64 = base64Encode(utf8.encode(css));

      final bootstrap = '''
(function () {
  if (window.__JANDALI_LOCAL_LEAFLET_BRIDGE__) return;
  window.__JANDALI_LOCAL_LEAFLET_BRIDGE__ = true;

  function decodeUtf8Base64(value) {
    return decodeURIComponent(Array.prototype.map.call(atob(value), function (c) {
      return '%' + ('00' + c.charCodeAt(0).toString(16)).slice(-2);
    }).join(''));
  }

  const leafletJs = decodeUtf8Base64('$jsBase64');
  const leafletCss = decodeUtf8Base64('$cssBase64');

  function injectLeaflet(frame) {
    try {
      if (!frame || !frame.src || frame.src.indexOf('/map.html') === -1) return;
      const doc = frame.contentDocument;
      if (!doc || !doc.head || !doc.documentElement) return;
      if (doc.documentElement.dataset.jandaliLeafletInjected === '1') return;

      const style = doc.createElement('style');
      style.setAttribute('data-jandali-local-leaflet', 'css');
      style.textContent = leafletCss + '\n' +
        '.jandali-red-pin{width:26px;height:26px;position:relative;background:#e53935;border:3px solid #fff;border-radius:50% 50% 50% 0;transform:rotate(-45deg);box-shadow:0 2px 7px #0006}' +
        '.jandali-red-pin:after{content:"";position:absolute;width:8px;height:8px;left:6px;top:6px;border-radius:50%;background:#fff}';
      doc.head.appendChild(style);

      const script = doc.createElement('script');
      script.setAttribute('data-jandali-local-leaflet', 'js');
      script.textContent = leafletJs;
      doc.head.appendChild(script);

      if (!frame.contentWindow.L) {
        throw new Error('Bundled Leaflet did not initialize in map iframe');
      }

      // Override the old 1–25 km map.html clamp with the requested 2–500 km.
      const leaflet = frame.contentWindow.L;
      const originalCircle = leaflet.circle;
      leaflet.circle = function (center, options) {
        const requested = Number(new URLSearchParams(frame.contentWindow.location.search).get('radius'));
        const radiusKm = Math.max(2, Math.min(500, requested || 25));
        return originalCircle.call(this, center, Object.assign({}, options, { radius: radiusKm * 1000 }));
      };
      // The old HTML draws a blue dot; show the agreed red location pin instead.
      leaflet.circleMarker = function (center) {
        const icon = leaflet.divIcon({
          className: '',
          html: '<div class="jandali-red-pin"></div>',
          iconSize: [32, 38],
          iconAnchor: [16, 34]
        });
        return leaflet.marker(center, { icon: icon, title: 'مركز البحث' });
      };

      doc.documentElement.dataset.jandaliLeafletInjected = '1';
      frame.contentWindow.dispatchEvent(new frame.contentWindow.Event('jandali-leaflet-ready'));
    } catch (error) {
      console.warn('Jandali local Leaflet injection failed:', error);
    }
  }

  function bindFrame(frame) {
    if (frame.dataset.jandaliLeafletBound === '1') return;
    frame.dataset.jandaliLeafletBound = '1';
    frame.addEventListener('load', function () { injectLeaflet(frame); });
    try {
      if (frame.contentDocument && frame.contentDocument.readyState === 'complete') {
        injectLeaflet(frame);
      }
    } catch (_) {}
  }

  function scanFrames() {
    document.querySelectorAll('iframe').forEach(function (frame) {
      if (frame.src && frame.src.indexOf('/map.html') !== -1) bindFrame(frame);
    });
  }

  function patchRadiusControl() {
    const heading = Array.from(document.querySelectorAll('h2')).find(function (node) {
      return (node.textContent || '').includes('حدد موقعك على الخريطة');
    });
    if (!heading) return;
    let root = heading;
    for (let depth = 0; depth < 8 && root; depth++, root = root.parentElement) {
      const input = root.querySelector && root.querySelector('input[type="range"]');
      if (!input) continue;
      if (input.dataset.jandaliRadiusPatched !== '1') {
        const originalSetAttribute = input.setAttribute.bind(input);
        input.setAttribute = function (name, value) {
          const key = String(name).toLowerCase();
          if (key === 'min') value = '2';
          if (key === 'max') value = '500';
          return originalSetAttribute(name, value);
        };
        const originalRemoveAttribute = input.removeAttribute.bind(input);
        input.removeAttribute = function (name) {
          const key = String(name).toLowerCase();
          if (key === 'min' || key === 'max') return;
          return originalRemoveAttribute(name);
        };
        Object.defineProperty(input, 'min', {
          configurable: true,
          get: function () { return '2'; },
          set: function () { originalSetAttribute('min', '2'); }
        });
        Object.defineProperty(input, 'max', {
          configurable: true,
          get: function () { return '500'; },
          set: function () { originalSetAttribute('max', '500'); }
        });
        input.dataset.jandaliRadiusPatched = '1';
      }
      input.setAttribute('min', '2');
      input.setAttribute('max', '500');
      Array.from(root.querySelectorAll('span')).forEach(function (span) {
        const label = (span.textContent || '').trim();
        if (label === '1 كم') span.textContent = '2 كم';
        if (label === '50 كم') span.textContent = '500 كم';
      });
      return;
    }
  }

  scanFrames();
  patchRadiusControl();
  new MutationObserver(function () {
    scanFrames();
    patchRadiusControl();
  }).observe(document.documentElement, {
    childList: true,
    subtree: true
  });
})();
''';

      await controller.runJavaScript(bootstrap);
    } catch (error, stack) {
      debugPrint('Local Leaflet asset injection failed: $error');
      debugPrintStack(stackTrace: stack);
    }
  }
}
