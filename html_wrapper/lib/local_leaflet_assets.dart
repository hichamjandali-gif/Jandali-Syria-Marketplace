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
      style.textContent = leafletCss;
      doc.head.appendChild(style);

      const script = doc.createElement('script');
      script.setAttribute('data-jandali-local-leaflet', 'js');
      script.textContent = leafletJs;
      doc.head.appendChild(script);

      if (!frame.contentWindow.L) {
        throw new Error('Bundled Leaflet did not initialize in map iframe');
      }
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

  scanFrames();
  new MutationObserver(scanFrames).observe(document.documentElement, {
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
