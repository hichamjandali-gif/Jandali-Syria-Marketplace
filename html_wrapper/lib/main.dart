import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'native_map_picker_page.dart';

const String marketUrl =
    'https://hichamjandali-gif.github.io/Jandali-Syria-Marketplace/?jandaliNativeApp=1';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ArabMarketApp());
}

class ArabMarketApp extends StatelessWidget {
  const ArabMarketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'السوق العربي',
      home: MarketWebViewPage(),
    );
  }
}

class MarketWebViewPage extends StatefulWidget {
  const MarketWebViewPage({super.key});

  @override
  State<MarketWebViewPage> createState() => _MarketWebViewPageState();
}

class _MarketWebViewPageState extends State<MarketWebViewPage> {
  final ImagePicker _picker = ImagePicker();
  WebViewController? _controller;
  bool _loading = true;
  bool _failed = false;
  int _progress = 0;
  String _error = '';
  bool _nativeMapOpen = false;

  @override
  void initState() {
    super.initState();
    _createWebView();
  }

  Future<void> _createWebView() async {
    try {
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setBackgroundColor(Colors.white);
      await controller.addJavaScriptChannel(
        'JandaliNativeMap',
        onMessageReceived: (message) {
          unawaited(_openNativeMap(message.message, controller));
        },
      );
      // WebView NavigationDelegate handles HTTPS page/link loading only.
      // It is unrelated to map routing or turn-by-turn navigation; keep it
      // to preserve the embedded marketplace's URL and scheme restrictions.
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null && uri.scheme.toLowerCase() == 'https') {
              return NavigationDecision.navigate;
            }
            // Ignore geo:, intent:, chrome:, tel:, file: and all non-HTTPS URLs.
            return NavigationDecision.prevent;
          },
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _failed = false;
                _error = '';
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
            unawaited(_installNativeMapBridge(controller));
          },
          onWebResourceError: (error) {
            if (error.description.contains('ERR_UNKNOWN_URL_SCHEME')) {
              return;
            }
            if (error.isForMainFrame == true && mounted) {
              setState(() {
                _failed = true;
                _loading = false;
                _error = error.description;
              });
            }
          },
        ),
      );

      if (controller.platform is AndroidWebViewController) {
        final android = controller.platform as AndroidWebViewController;
        await android.setAllowFileAccess(true);
        await android.setAllowContentAccess(true);
        await android.setOnShowFileSelector(_selectFiles);
      }

      await controller.loadRequest(Uri.parse(marketUrl));
      if (mounted) setState(() => _controller = controller);
    } catch (error) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }


  Future<void> _installNativeMapBridge(WebViewController controller) async {
    const script = r'''
(function () {
  if (window.__JANDALI_NATIVE_MAP_OBSERVER__) return;
  window.__JANDALI_NATIVE_MAP_OBSERVER__ = true;
  let opened = false;

  function scan() {
    const frame = Array.from(document.querySelectorAll('iframe'))
      .find((item) => /\/map\.html(?:\?|$)/.test(item.src || ''));
    if (!frame) {
      opened = false;
      return;
    }
    if (opened || !window.JandaliNativeMap) return;

    try {
      const url = new URL(frame.src, window.location.href);
      const latitude = Number(url.searchParams.get('lat'));
      const longitude = Number(url.searchParams.get('lon'));
      const radiusKm = Number(url.searchParams.get('radius')) || 25;
      if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) return;
      opened = true;
      window.JandaliNativeMap.postMessage(JSON.stringify({
        action: 'open',
        latitude: latitude,
        longitude: longitude,
        radiusKm: radiusKm
      }));
    } catch (error) {
      console.warn('Jandali native map bridge:', error);
    }
  }

  new MutationObserver(scan).observe(document.documentElement, {
    childList: true,
    subtree: true,
    attributes: true,
    attributeFilter: ['src']
  });
  scan();
})();
''';
    try {
      await controller.runJavaScript(script);
    } catch (error) {
      debugPrint('Native map bridge installation failed: $error');
    }
  }

  Future<void> _openNativeMap(
    String rawMessage,
    WebViewController controller,
  ) async {
    if (!mounted || _nativeMapOpen) return;
    Map<String, dynamic> message;
    try {
      message = jsonDecode(rawMessage) as Map<String, dynamic>;
    } catch (_) {
      debugPrint('Ignoring invalid native map message');
      return;
    }
    if (message['action'] != 'open') return;

    final latitude = (message['latitude'] as num?)?.toDouble();
    final longitude = (message['longitude'] as num?)?.toDouble();
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      debugPrint('Ignoring native map request with invalid coordinates');
      return;
    }

    _nativeMapOpen = true;
    try {
      final result = await Navigator.of(context).push<NativeMapSelection>(
        MaterialPageRoute(
          builder: (_) => NativeMapPickerPage(
            initialLatitude: latitude,
            initialLongitude: longitude,
            initialRadiusKm: ((message['radiusKm'] as num?)?.round() ?? 25)
                .clamp(2, 500)
                .toInt(),
          ),
        ),
      );
      if (!mounted || result == null) return;

      final detail = <String, dynamic>{
        'name': result.label.isEmpty
            ? '${result.latitude.toStringAsFixed(5)}, ${result.longitude.toStringAsFixed(5)}'
            : result.label,
        'latitude': result.latitude,
        'longitude': result.longitude,
        'radiusKm': result.radiusKm,
        'city': result.city,
        'country': result.country,
        'postalCode': result.postalCode,
        'district': result.district,
      };
      await controller.runJavaScript(
        "window.dispatchEvent(new CustomEvent('jandaliNativeLocationSelected', "
        "{detail: ${jsonEncode(detail)} }));",
      );
    } catch (error, stack) {
      debugPrint('Native map screen failed: $error');
      debugPrintStack(stackTrace: stack);
    } finally {
      _nativeMapOpen = false;
    }
  }

  String _fileUri(XFile file) {
    final path = file.path;
    if (path.startsWith('content://') || path.startsWith('file://')) {
      return path;
    }
    return Uri.file(path).toString();
  }

  Future<List<String>> _selectFiles(FileSelectorParams params) async {
    try {
      final accepts = params.acceptTypes.join(',').toLowerCase();
      final acceptsImages =
          accepts.isEmpty || accepts.contains('image/') || accepts.contains('*/*');
      if (!acceptsImages || params.mode == FileSelectorMode.save) {
        return <String>[];
      }

      if (params.isCaptureEnabled) {
        final photo = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
          maxWidth: 1200,
          maxHeight: 1200,
        );
        return photo == null ? <String>[] : <String>[_fileUri(photo)];
      }

      if (params.mode == FileSelectorMode.openMultiple) {
        final photos = await _picker.pickMultiImage(
          imageQuality: 80,
          maxWidth: 1200,
          maxHeight: 1200,
        );
        return photos.map(_fileUri).toList(growable: false);
      }

      final photo = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      return photo == null ? <String>[] : <String>[_fileUri(photo)];
    } catch (_) {
      return <String>[];
    }
  }

  Future<void> _goBack() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
    } else {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Stack(
            children: [
              if (controller != null && !_failed)
                WebViewWidget(controller: controller),
              if (_failed)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off, size: 42, color: Colors.grey),
                        const SizedBox(height: 12),
                        const Text(
                          'تعذر فتح السوق',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(_error, textAlign: TextAlign.center),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: () {
                            setState(() {
                              _failed = false;
                              _loading = true;
                            });
                            if (_controller != null) {
                              _controller!.reload();
                            } else {
                              _createWebView();
                            }
                          },
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_loading && !_failed)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    value: _progress == 0 ? null : _progress / 100,
                    minHeight: 2,
                    color: const Color(0xFF16834A),
                    backgroundColor: Colors.white,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
