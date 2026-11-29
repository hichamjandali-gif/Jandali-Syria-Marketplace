import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:webview_flutter/webview_flutter.dart';

const Color _mapGreen = Color(0xFF16834A);
const String _mapHost = 'hichamjandali-gif.github.io';

class NativeMapSelection {
  const NativeMapSelection({
    required this.latitude,
    required this.longitude,
    required this.radiusKm,
    required this.city,
    required this.country,
    required this.postalCode,
    required this.district,
  });

  final double latitude;
  final double longitude;
  final int radiusKm;
  final String city;
  final String country;
  final String postalCode;
  final String district;

  String get label => [
        if (postalCode.isNotEmpty) postalCode,
        if (city.isNotEmpty) city,
        if (country.isNotEmpty) country,
      ].join(' ');
}

Uri _leafletMapUri(double latitude, double longitude, int radiusKm) {
  return Uri.https(
    _mapHost,
    '/Jandali-Syria-Marketplace/map.html',
    {
      'lat': latitude.toStringAsFixed(7),
      'lon': longitude.toStringAsFixed(7),
      'radius': radiusKm.clamp(2, 500).toString(),
    },
  );
}

class NativeMapPickerPage extends StatefulWidget {
  const NativeMapPickerPage({
    super.key,
    required this.initialLatitude,
    required this.initialLongitude,
    required this.initialRadiusKm,
  });

  final double initialLatitude;
  final double initialLongitude;
  final int initialRadiusKm;

  @override
  State<NativeMapPickerPage> createState() => _NativeMapPickerPageState();
}

class _NativeMapPickerPageState extends State<NativeMapPickerPage> {
  late double _latitude;
  late double _longitude;
  late int _radiusKm;
  WebViewController? _controller;
  bool _busy = false;
  String _status = 'الخريطة جاهزة؛ يمكنك البحث عن المدينة في شاشة السوق';

  @override
  void initState() {
    super.initState();
    _latitude = widget.initialLatitude;
    _longitude = widget.initialLongitude;
    _radiusKm = widget.initialRadiusKm.clamp(2, 500).toInt();
    unawaited(_createMap());
  }

  Future<void> _createMap() async {
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setBackgroundColor(const Color(0xFFE8EAED));
    await controller.loadRequest(_leafletMapUri(_latitude, _longitude, _radiusKm));
    if (mounted) setState(() => _controller = controller);
  }

  Future<void> _reloadMap() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.loadRequest(_leafletMapUri(_latitude, _longitude, _radiusKm));
  }

  Future<void> _useGps() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = 'جارٍ تحديد موقعك…';
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('خدمة الموقع مغلقة؛ ابحث عن المدينة يدوياً في شاشة السوق');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('إذن GPS غير متاح');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      _latitude = position.latitude;
      _longitude = position.longitude;
      await _reloadMap();
      if (mounted) {
        setState(() => _status = 'تم تحديد إحداثيات موقعك');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _status = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _confirm() {
    Navigator.of(context).pop(
      NativeMapSelection(
        latitude: _latitude,
        longitude: _longitude,
        radiusKm: _radiusKm,
        city: '',
        country: '',
        postalCode: '',
        district: '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'تأكيد المكان',
          onPressed: _confirm,
          icon: const Icon(Icons.check),
        ),
        title: const Text('اختر موقع البحث'),
        backgroundColor: _mapGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const Text('Umkreis'),
                const Spacer(),
                Text('$_radiusKm km'),
              ],
            ),
          ),
          Slider(
            value: _radiusKm.toDouble(),
            min: 2,
            max: 500,
            divisions: 498,
            activeColor: _mapGreen,
            onChanged: (value) {
              setState(() => _radiusKm = value.round());
              unawaited(_reloadMap());
            },
          ),
          Expanded(
            child: controller == null
                ? const Center(child: CircularProgressIndicator())
                : WebViewWidget(controller: controller),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _status,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'موقعي GPS (اختياري)',
                  onPressed: _busy ? null : _useGps,
                  icon: const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NativeMapPreviewPage extends StatefulWidget {
  const NativeMapPreviewPage({
    super.key,
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  @override
  State<NativeMapPreviewPage> createState() => _NativeMapPreviewPageState();
}

class _NativeMapPreviewPageState extends State<NativeMapPreviewPage> {
  WebViewController? _controller;

  @override
  void initState() {
    super.initState();
    unawaited(_createMap());
  }

  Future<void> _createMap() async {
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setBackgroundColor(const Color(0xFFE8EAED));
    await controller.loadRequest(
      _leafletMapUri(widget.latitude, widget.longitude, 2),
    );
    if (mounted) setState(() => _controller = controller);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(
        title: const Text('موقع الإعلان'),
        backgroundColor: _mapGreen,
        foregroundColor: Colors.white,
      ),
      body: controller == null
          ? const Center(child: CircularProgressIndicator())
          : WebViewWidget(controller: controller),
    );
  }
}
