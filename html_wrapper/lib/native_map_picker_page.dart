import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre/maplibre.dart';

const String _openFreeMapStyle =
    'https://tiles.openfreemap.org/styles/liberty';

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
  static const Color _green = Color(0xFF16834A);
  static const Color _blue = Color(0xFF1677FF);

  late Geographic _center;
  late int _radiusKm;
  MapController? _mapController;
  final TextEditingController _searchController = TextEditingController();
  final Geocoding _geocoding = Geocoding();

  bool _busy = false;
  DateTime? _lastSearchRequestAt;
  String _city = '';
  String _country = '';
  String _postalCode = '';
  String _district = '';
  String _status = 'اضغط على الخريطة لاختيار مركز البحث';
  String _mapError = '';

  @override
  void initState() {
    super.initState();
    _center = Geographic(lon: widget.initialLongitude, lat: widget.initialLatitude);
    _radiusKm = widget.initialRadiusKm.clamp(2, 500).toInt();
    unawaited(_resolveAddress(_center, moveCamera: false));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  double _zoomForRadius() {
    final screen = MediaQuery.sizeOf(context);
    final mapWidth = screen.width;
    final mapHeight = math.max(280.0, screen.height - 290.0);
    final usablePixels = math.min(mapWidth, mapHeight) * 0.78;
    final latitudeFactor =
        math.cos((_center.lat * math.pi) / 180).abs().clamp(0.05, 1.0);
    final metersPerPixelAtZoomZero = 156543.03392 * latitudeFactor;
    final requiredMetersPerPixel = (2 * _radiusKm * 1000) / usablePixels;
    final zoom = math.log(metersPerPixelAtZoomZero / requiredMetersPerPixel) /
        math.ln2;
    return zoom.clamp(2.0, 17.0).toDouble();
  }

  Future<void> _moveCamera() async {
    final controller = _mapController;
    if (controller == null) return;
    try {
      await controller.animateCamera(
        CameraUpdate.position(
          center: _center,
          zoom: _zoomForRadius(),
        ),
      );
    } catch (error) {
      debugPrint('MapLibre camera update failed: $error');
    }
  }

  List<Geographic> _circleRing() {
    const earthRadiusMeters = 6371008.8;
    const segments = 80;
    final angularDistance = (_radiusKm * 1000) / earthRadiusMeters;
    final latitude1 = _center.lat * math.pi / 180;
    final longitude1 = _center.lon * math.pi / 180;
    final points = <Geographic>[];

    for (var index = 0; index <= segments; index++) {
      final bearing = (2 * math.pi * index) / segments;
      final latitude2 = math.asin(
        math.sin(latitude1) * math.cos(angularDistance) +
            math.cos(latitude1) *
                math.sin(angularDistance) *
                math.cos(bearing),
      );
      final longitude2 = longitude1 +
          math.atan2(
            math.sin(bearing) *
                math.sin(angularDistance) *
                math.cos(latitude1),
            math.cos(angularDistance) -
                math.sin(latitude1) * math.sin(latitude2),
          );
      points.add(
        Geographic(
          lon: ((longitude2 * 180 / math.pi + 540) % 360) - 180,
          lat: latitude2 * 180 / math.pi,
        ),
      );
    }
    return points;
  }

  Future<void> _resolveAddress(
    Geographic point, {
    bool moveCamera = true,
  }) async {
    if (moveCamera) await _moveCamera();
    try {
      final places = await _geocoding.placemarkFromCoordinates(
        point.lat,
        point.lon,
      );
      if (!mounted) return;
      if (places.isEmpty) {
        setState(() {
          _city = '';
          _country = '';
          _postalCode = '';
          _district = '';
          _status = 'تم تحديد الإحداثيات؛ لم يتوفر عنوان نصّي لهذه النقطة';
        });
        return;
      }

      final place = places.first;
      final city = <String?>[
        place.locality,
        place.subAdministrativeArea,
        place.administrativeArea,
      ].whereType<String>().firstWhere(
            (value) => value.trim().isNotEmpty,
            orElse: () => '',
          );

      setState(() {
        _city = city.trim();
        _country = (place.country ?? '').trim();
        _postalCode = (place.postalCode ?? '').trim();
        _district = [
          place.subLocality,
          place.thoroughfare,
        ]
            .whereType<String>()
            .where((value) => value.trim().isNotEmpty)
            .join('، ');
        final addressLabel = [
          if (_postalCode.isNotEmpty) _postalCode,
          if (_city.isNotEmpty) _city,
          if (_country.isNotEmpty) _country,
        ].join(' ');
        if (addressLabel.isNotEmpty) {
          _searchController.text = addressLabel;
        }
        _status = _city.isEmpty
            ? 'الموقع محدد بالإحداثيات؛ يرجى التأكد من اسم المدينة'
            : 'الموقع المحدد: $_city';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status =
            'تم تحديد الموقع، لكن تعذّر جلب اسم العنوان. يمكنك تأكيد الإحداثيات.';
      });
    }
  }

  Future<void> _useGps() async {
    setState(() {
      _busy = true;
      _status = 'جارٍ تحديد موقع الهاتف…';
    });
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        throw Exception('فعّل خدمة الموقع GPS في الهاتف ثم أعد المحاولة');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('لم يُسمح للتطبيق باستخدام موقع الهاتف');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      _center = Geographic(lon: position.longitude, lat: position.latitude);
      if (mounted) setState(() {});
      await _resolveAddress(_center);
    } catch (error) {
      if (mounted) {
        setState(() {
          _status = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _searchPlace() async {
    final query = _searchController.text.trim();
    if (query.isEmpty || _busy) return;

    setState(() {
      _busy = true;
      _status = 'جارٍ البحث عن $query…';
    });

    HttpClient? client;
    try {
      // Nominatim is used only after an explicit user search (never autocomplete).
      // Keep requests at least one second apart and identify this app.
      final now = DateTime.now();
      final previous = _lastSearchRequestAt;
      if (previous != null) {
        final wait = const Duration(seconds: 1) - now.difference(previous);
        if (wait > Duration.zero) await Future<void>.delayed(wait);
      }
      _lastSearchRequestAt = DateTime.now();

      client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        <String, String>{
          'q': query,
          'format': 'jsonv2',
          'addressdetails': '1',
          'limit': '5',
          'accept-language': 'ar,de,en',
        },
      );
      final request = await client.getUrl(uri);
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'JandaliSyriaMarketplace/1.0',
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
            const Duration(seconds: 18),
          );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Geocoding HTTP ${response.statusCode}');
      }

      final decoded = jsonDecode(body);
      if (decoded is! List || decoded.isEmpty || decoded.first is! Map) {
        throw const FormatException('No geocoding result');
      }
      final result = Map<String, dynamic>.from(decoded.first as Map);
      final latitude = double.tryParse('${result['lat'] ?? ''}');
      final longitude = double.tryParse('${result['lon'] ?? ''}');
      if (latitude == null ||
          longitude == null ||
          !latitude.isFinite ||
          !longitude.isFinite ||
          latitude.abs() > 90 ||
          longitude.abs() > 180) {
        throw const FormatException('Invalid geocoding coordinates');
      }

      final address = result['address'] is Map
          ? Map<String, dynamic>.from(result['address'] as Map)
          : <String, dynamic>{};
      String firstAddressValue(List<String> keys) {
        for (final key in keys) {
          final value = (address[key] ?? '').toString().trim();
          if (value.isNotEmpty) return value;
        }
        return '';
      }

      _center = Geographic(lon: longitude, lat: latitude);
      _postalCode = firstAddressValue(const ['postcode']);
      _city = firstAddressValue(const [
        'city',
        'town',
        'village',
        'municipality',
        'county',
        'state',
      ]);
      _country = firstAddressValue(const ['country']);
      _district = firstAddressValue(const [
        'suburb',
        'neighbourhood',
        'quarter',
      ]);
      if (_city.isEmpty) {
        _city = (result['name'] ?? '').toString().trim();
      }

      if (!mounted) return;
      setState(() {
        _status = _city.isEmpty
            ? 'تم العثور على الموقع؛ يمكنك تأكيده على الخريطة'
            : 'تم العثور على $_city';
      });
      await _moveCamera();
    } catch (error) {
      if (mounted) {
        setState(() {
          _status =
              'لم نعثر على المكان. جرّب كتابة المدينة مع الدولة، مثل: دمشق، سوريا';
        });
      }
      debugPrint('Place search failed: $error');
    } finally {
      client?.close(force: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  void _selectPoint(Geographic point) {
    setState(() {
      _center = point;
      _status = 'تم تغيير مركز البحث';
    });
    unawaited(_resolveAddress(point));
  }

  void _confirm() {
    Navigator.of(context).pop(
      NativeMapSelection(
        latitude: _center.lat,
        longitude: _center.lon,
        radiusKm: _radiusKm,
        city: _city,
        country: _country,
        postalCode: _postalCode,
        district: _district,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final circle = Feature(
      geometry: Polygon.from([_circleRing()]),
    );
    final marker = Feature(
      geometry: Point(_center),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'تأكيد المكان',
          icon: const Icon(Icons.check),
          onPressed: _confirm,
        ),
        title: const Text('اختر موقع البحث'),
        backgroundColor: _green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'الإشعارات القانونية وتراخيص الخرائط',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'السوق العربي',
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchPlace(),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن مدينة أو حي أو عنوان',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _busy ? null : _searchPlace,
                  icon: const Icon(Icons.arrow_forward),
                  style: IconButton.styleFrom(backgroundColor: _green),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Umkreis',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$_radiusKm km',
                      style: const TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _radiusKm.toDouble(),
                  min: 2,
                  max: 500,
                  divisions: 498,
                  activeColor: _green,
                  onChanged: (value) {
                    setState(() => _radiusKm = value.round());
                    unawaited(_moveCamera());
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                MapLibreMap(
                  options: MapOptions(
                    style: MapStyle.url(_openFreeMapStyle),
                    initCamera: CameraUpdate.position(
                      center: _center,
                      zoom: _zoomForRadius(),
                    ),
                    minZoom: 2,
                    maxZoom: 19,
                    movements: const MapMovements(
                      pitch: false,
                      rotate: false,
                    ),
                  ),
                  onMapCreated: (controller) {
                    _mapController = controller;
                    unawaited(_moveCamera());
                  },
                  onStyleLoaded: (_) {
                    if (mounted) setState(() => _mapError = '');
                  },
                  onError: (event) {
                    if (mounted) {
                      setState(() => _mapError = event.message);
                    }
                  },
                  onClick: (event) => _selectPoint(event.point),
                  layers: [
                    PolygonLayer(
                      polygons: [circle],
                      color: const .literal(Color(0x261677FF)),
                      outlineColor: const .literal(_blue),
                    ),
                    MarkerLayer(
                      points: [marker],
                      icon: .iconData(
                        Icons.location_on,
                        color: Colors.red,
                        size: 44,
                      ),
                      iconAnchor: const .literal(IconAnchor.bottom),
                    ),
                  ],
                  children: const [
                    SourceAttribution(),
                    MapCompass(),
                    MapScalebar(),
                  ],
                ),
                if (_mapError.isNotEmpty)
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          'تعذّر تحميل الخريطة: $_mapError',
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 14,
                  bottom: 18,
                  child: FloatingActionButton(
                    heroTag: 'native-map-gps',
                    backgroundColor: Colors.white,
                    foregroundColor: _green,
                    onPressed: _busy ? null : _useGps,
                    child: const Icon(Icons.my_location),
                  ),
                ),
                if (_busy)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(color: _green),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _status,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                if (_city.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      [
                        if (_postalCode.isNotEmpty) _postalCode,
                        _city,
                        _country,
                      ].where((part) => part.isNotEmpty).join('، '),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: _confirm,
                    style: FilledButton.styleFrom(backgroundColor: _green),
                    child: const Text(
                      'تأكيد الموقع ونطاق البحث',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class NativeMapPreviewPage extends StatelessWidget {
  const NativeMapPreviewPage({
    super.key,
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final point = Geographic(lon: longitude, lat: latitude);
    return Scaffold(
      appBar: AppBar(
        title: const Text('موقع الإعلان'),
        backgroundColor: const Color(0xFF16834A),
        foregroundColor: Colors.white,
      ),
      body: MapLibreMap(
        options: MapOptions(
          style: MapStyle.url(_openFreeMapStyle),
          initCamera: CameraUpdate.position(
            center: point,
            zoom: 15,
          ),
          minZoom: 2,
          maxZoom: 19,
          movements: const MapMovements(
            pitch: false,
            rotate: false,
          ),
        ),
        layers: [
          MarkerLayer(
            points: [Feature(geometry: Point(point))],
            icon: .iconData(
              Icons.location_on,
              color: Colors.red,
              size: 48,
            ),
            iconAnchor: const .literal(IconAnchor.bottom),
          ),
        ],
        children: const [
          SourceAttribution(),
          MapCompass(),
          MapScalebar(),
        ],
      ),
    );
  }
}
