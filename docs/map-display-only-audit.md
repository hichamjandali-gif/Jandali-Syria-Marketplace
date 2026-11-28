# Map display-only audit — experimental branch

Branch: `feature/google-maps-native-kassel`

## Scope

The marketplace needs only:
1. Search-area selection: center pin, radius circle, radius slider, camera fit, GPS location and confirmation.
2. Listing location preview: one pin at the listing coordinates.

There is no requirement for road routing, turn-by-turn navigation, route lines, maneuvers, voice instructions, traffic routing or driver guidance.

## Audit of the current experimental implementation

- `native_map_picker_page.dart` contains a map widget, one draggable location marker, one radius circle, a radius slider, camera updates, GPS permission/location and reverse geocoding.
- It contains no route calculation, route polyline, maneuver, turn-by-turn or voice-guidance implementation.
- `main.dart` contains Flutter WebView's `NavigationDelegate`. This is not map navigation: it controls which web URLs the embedded marketplace page may open and blocks non-HTTPS schemes. It is intentionally retained because deleting it would remove WebView URL/security handling, not remove driving directions.
- `map.html` does not load a navigation or routing SDK.
- Current renderer on this experimental branch is Google Maps SDK for display only. Google Maps Platform's official prohibited-territories list includes Syria; do not use this branch's Google map renderer for the Syria launch. No API key or billing account has been created by this work.
- This branch is not merged and is not a release candidate.

## Provider comparison conclusions (display-only)

| Option | Renderer / data | Display features | Cost / restrictions |
|---|---|---|---|
| MapLibre Flutter + OpenStreetMap data | Native MapLibre renderer; OSM-derived vector tiles such as OpenFreeMap | Marker, circle, camera, GPS location and gestures | MapLibre has no usage fee or key of its own. OpenFreeMap states commercial use is allowed and its public instance is free with no request cap, but offers no SLA and can change/discontinue service. OSM attribution and data licence obligations apply. |
| flutter_map + OSM raster tiles | Flutter renderer; tiles supplied by a separate provider | Marker, CircleLayer, camera and gestures | The flutter_map package is free. The public OSMF tile server is not a production tile-hosting entitlement: usage policy requires attribution, caching and identification, forbids bulk downloading, and offers no SLA; use an appropriate commercial tile provider or host tiles for production. |
| TomTom Map Display API | TomTom raster/vector map tiles; a renderer such as MapLibre or flutter_map is still required | Display only; app draws marker/circle and controls camera | TomTom pricing page lists 200,000 free monthly vector-tile requests and 200,000 free monthly Orbis raster-tile requests. Syria is marked simplified coverage (★), while Germany and several Arab markets are detailed (✔). The coverage table is not a guarantee of street-level completeness or legal authorization; review current terms before production. |

## Important geographic-data limitation

A renderer does not create map data. OSM-based maps can display all requested Syrian cities, but detail depends on the underlying community mapping. HOT's 2025–2026 Syria remapping work reports material gaps in buildings, roads and populated places. The app must field-check Damascus, Aleppo, Homs, Hama, Latakia, Tartus, Daraa, As-Suwayda, Deir ez-Zor, Al-Hasakah, Raqqa and Idlib before claiming Kleinanzeigen-level detail.

## GPS and address are separate from map rendering

- GPS provides latitude/longitude.
- City, postcode and country require a separate reverse-geocoding source; a tile renderer does not provide these fields.
- The selected radius is a marketplace search parameter. The blue circle is a visual representation of that radius; camera bounds are computed from the circle. Neither operation needs routing.

## Decision status

No provider has been selected for production in this audit. No map SDK has been swapped in this commit. No API key, billing account, database migration, listing/account/photo change, release or merge has been performed.
