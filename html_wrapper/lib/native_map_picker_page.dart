import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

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
  late LatLng _center;
  late int _radiusKm;
  GoogleMapController? _mapController;
  final TextEditingController _searchController = TextEditingController();
  final Geocoding _geocoding = Geocoding();
  bool _busy = false;
  String _city = '';
  String _country = '';
  String _postalCode = '';
  String _district = '';
  String _status = 'حرّك الخريطة أو اضغط على نقطة لاختيار الموقع';

  @override
  void initState() {
    super.initState();
    _center = LatLng(widget.initialLatitude, widget.initialLongitude);
    _radiusKm = widget.initialRadiusKm.clamp(2, 500).toInt();
    _resolveAddress(_center, moveCamera: false);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  double get _zoom {
    final value = 14.2 - (math.log(_radiusKm / 2) / math.ln2);
    return value.clamp(3.0, 16.0).toDouble();
  }

  Future<void> _moveCamera() async {
    final controller = _mapController;
    if (controller == null) return;
    await controller.animateCamera(
      CameraUpdate.newLatLngZoom(_center, _zoom),
    );
  }

  Future<void> _resolveAddress(LatLng point, {bool moveCamera = true}) async {
    if (moveCamera) await _moveCamera();
    try {
      final places = await _geocoding.placemarkFromCoordinates(
        point.latitude,
        point.longitude,
      );
      if (!mounted) return;
      if (places.isEmpty) {
        setState(() => _status = 'تم تحديد الإحداثيات؛ لم يتوفر عنوان نصّي لهذه النقطة');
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
        ].whereType<String>().where((value) => value.trim().isNotEmpty).join('، ');
        _status = _city.isEmpty
            ? 'الموقع محدد بالإحداثيات؛ يرجى تأكيد اسم المدينة'
            : 'الموقع المحدد: ${_city}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = 'تم تحديد الموقع، لكن تعذّر جلب اسم العنوان. يمكنك تأكيد الإحداثيات.';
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
      _center = LatLng(position.latitude, position.longitude);
      await _resolveAddress(_center);
    } catch (error) {
      if (mounted) setState(() => _status = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _searchPlace() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _busy = true;
      _status = 'جارٍ البحث عن $query…';
    });
    try {
      final locations = await _geocoding.locationFromAddress(query);
      if (locations.isEmpty) throw Exception('لم يتم العثور على المكان');
      final location = locations.first;
      _center = LatLng(location.latitude, location.longitude);
      await _resolveAddress(_center);
    } catch (error) {
      if (mounted) {
        setState(() => _status = 'تعذّر العثور على المكان. أضف اسم الدولة إلى البحث.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _confirm() {
    Navigator.of(context).pop(
      NativeMapSelection(
        latitude: _center.latitude,
        longitude: _center.longitude,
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
    final circle = Circle(
      circleId: const CircleId('search-radius'),
      center: _center,
      radius: _radiusKm * 1000.0,
      strokeColor: const Color(0xFF1677FF),
      strokeWidth: 2,
      fillColor: const Color(0x331677FF),
    );
    final marker = Marker(
      markerId: const MarkerId('selected-location'),
      position: _center,
      draggable: true,
      onDragEnd: (point) {
        setState(() => _center = point);
        _resolveAddress(point);
      },
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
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
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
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
          Expanded(
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _center,
                    zoom: _zoom,
                  ),
                  myLocationEnabled: false,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: true,
                  mapToolbarEnabled: false,
                  compassEnabled: true,
                  circles: {circle},
                  markers: {marker},
                  onMapCreated: (controller) {
                    _mapController = controller;
                    _moveCamera();
                  },
                  onTap: (point) {
                    setState(() => _center = point);
                    _resolveAddress(point);
                  },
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('نطاق البحث', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text('$_radiusKm كم',
                        style: const TextStyle(color: _green, fontWeight: FontWeight.w800)),
                  ],
                ),
                Slider(
                  value: _radiusKm.toDouble(),
                  min: 2,
                  max: 500,
                  divisions: 498,
                  activeColor: _green,
                  onChanged: (value) => setState(() => _radiusKm = value.round()),
                  onChangeEnd: (_) => _moveCamera(),
                ),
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
                    child: const Text('تأكيد الموقع ونطاق البحث',
                        style: TextStyle(fontWeight: FontWeight.w800)),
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
