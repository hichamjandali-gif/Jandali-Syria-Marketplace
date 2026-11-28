# MapLibre display-only implementation — experimental branch

Branch: `feature/google-maps-native-kassel`

## Decision

The selected implementation for the experimental Android wrapper is:

- Renderer: MapLibre Flutter `maplibre: ^0.4.0` (MapLibre Native on Android).
- Basemap/style provider: OpenFreeMap Liberty style at `https://tiles.openfreemap.org/styles/liberty`.
- Data: OpenStreetMap-derived OpenMapTiles vector data.
- GPS: existing `geolocator` dependency.
- Address lookup/search: existing `geocoding` dependency, which is separate from the map renderer.

MapLibre itself has no usage fee and needs no API key. OpenFreeMap says commercial use is allowed and its public instance is free without a published request cap; it does not offer an SLA and may change or discontinue the public service. A self-hosted or alternative tile provider remains a future continuity option.

## Implemented in this branch

1. Replaced the `google_maps_flutter` dependency with MapLibre 0.4.
2. Replaced the native location picker renderer with MapLibre + OpenFreeMap.
3. Draws a red location marker and a geographic blue radius polygon (not a fixed screen-pixel circle).
4. Radius slider remains 2–500 km; changing it updates the circle and camera zoom around the selected center.
5. Map taps, GPS and place search update the selected center.
6. Added a listing-location preview screen that shows a single red pin only.
7. Connected the Android WebView bridge to the existing search-area OpenStreetMap embed and the listing detail address action.
8. Removed the Google Maps API key requirement and Google map manifest metadata from the experimental friend-build workflow.
9. Added an Android debug APK compile step to the branch analysis workflow. This is a CI compile check only, not a distributable release.

## Display-only scope

There is no route calculation, road polyline, turn-by-turn navigation, maneuver list, voice guidance, traffic routing or driver guidance. The listing preview is a pin-only map. The search-area screen has a center pin and radius circle.

The `NavigationDelegate` in `main.dart` remains because it handles HTTPS navigation inside the WebView and blocks non-HTTPS URL schemes. It is not map routing.

## Known limitations — not yet verified

- The source changes have been committed, but Flutter dependency resolution, Dart analysis, Android compilation and real-device operation must be verified by the GitHub Actions run and a physical phone test. Do not treat this branch as release-ready until those checks pass.
- The existing geocoding package is retained. Its coverage and service limits in Syria have not been independently validated here.
- OpenFreeMap/OSM street-level detail varies by city and neighbourhood. Do not claim complete Syrian street or building coverage before field testing.
- The selected radius is now applied by the existing client-side distance filter to the main text-search results and category results. It only filters the listings already loaded by the current web layer; it is not a server-side PostGIS/RPC query and is not sufficient for a large marketplace. Ads without valid `lat`/`lng` are excluded when a center is selected. A separate, approved backend phase is still needed for complete scalable radius search.
- Listing preview requires valid `lat` and `lng` coordinates on the listing. Listings without coordinates show a message instead of inventing a location.
- OpenFreeMap's public instance has no SLA. Plan a provider switch or self-hosting before depending on it for a high-availability commercial service.

## Required verification

- GitHub Actions: `flutter pub get`, `flutter analyze --no-fatal-infos`, and `flutter build apk --debug`.
- Physical Android phone: map style loads, pan/zoom works, radius 2/45/130/500 km remains centered and fits the view, GPS permission flow works, place search works where supported, confirmation returns coordinates and radius, listing preview shows only its pin.
- Regression checks: photo picker (single/multiple), upload, authentication and app back navigation must remain unaffected.

## Protected scope

This work is limited to `feature/google-maps-native-kassel`. It does not merge to `main`, create a release, change Supabase data/schema, alter account records, or intentionally change photo selection/upload code. No Google Maps API key or billing setup is used by this implementation.


## CI verification — 2026-11-28

GitHub Actions run: [Native MapLibre Flutter analysis #20](https://github.com/hichamjandali-gif/Jandali-Syria-Marketplace/actions/runs/46200906490)

- Flutter: 3.50.1 stable.
- Dart: 3.14.0 stable.
- `flutter pub get`: passed.
- `flutter analyze --no-fatal-infos`: passed with two informational deprecation notices for `package:flutter/material.dart` in `main.dart` and `native_map_picker_page.dart`; no Dart errors were reported.
- Temporary Android scaffold generation: passed, using package `com.jandali.arabmarket`.
- `flutter build apk --debug`: passed; runner log confirms `Built build/app/outputs/flutter-apk/app-debug.apk`.
- The debug APK was built on the CI runner only; it was not uploaded as an artifact, released, or installed on a physical phone.
- Physical Samsung A71 validation remains outstanding. This CI result confirms dependency resolution, static analysis exit status and Android debug compilation; it does not prove runtime map tile loading, GPS, geocoding, or touch/camera behavior on-device.
