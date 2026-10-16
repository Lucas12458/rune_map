
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../utils/geo_utils.dart';

class MapLayerManager {
  final MapLibreMapController controller;

  MapLayerManager(this.controller);

  // Identifiants des sources et couches
  static const String pacDotsSourceId = 'pac-dots-source';
  static const String pacDotsLayerId = 'pac-dots-layer';

  static const String startZoneSourceId = 'start-zone-source';
  static const String startZoneFillId = 'start-zone-fill';
  static const String startZoneLineId = 'start-zone-line';

  static const String approachSourceId = 'approach-line-source';
  static const String approachLayerId = 'approach-line-layer';

  bool _isStartGroundZoneAdded = false;
  bool _isApproachLayerAdded = false;
  bool _isPacDotsLayerAdded = false;
  Line? _trackLine;
  Symbol? _finishSymbol;

  // ---------------------------------------------------------------------------
  // 1. TRACÉ PRINCIPAL
  // ---------------------------------------------------------------------------

  Future<void> displayTrackRoute(List<LatLng> geometry) async {
    if (geometry.isEmpty) return;

    if (_trackLine != null) {
      try {
        await controller.removeLine(_trackLine!);
      } catch (_) {}
    }

    _trackLine = await controller.addLine(
      LineOptions(
        geometry: geometry,
        lineColor: "#2196F3",
        lineWidth: 5.0,
        lineOpacity: 0.85,
      ),
    );

    final isLoop = _isLoopTrack(geometry);
    await displayStartGroundZone(geometry.first, isLoop: isLoop);
    await addStartAndEndMarkers(geometry);
  }

  Future<void> clearTrackRoute() async {
    if (_trackLine != null) {
      try {
        await controller.removeLine(_trackLine!);
      } catch (_) {}
      _trackLine = null;
    }
    await clearStartGroundZone();
    await clearStartAndEndMarkers();
    await clearPacDots();
    await clearApproachLine();
  }

  // ---------------------------------------------------------------------------
  // 2. PAC-GOMMES (SYMBOL LAYER)
  // ---------------------------------------------------------------------------

  Future<void> displayPacDots(List<ll.LatLng> dots) async {
    final geojson = GeoUtils.pacDotsToGeoJson(dots);

    try {
      if (!_isPacDotsLayerAdded) {
        await controller.addGeoJsonSource(pacDotsSourceId, geojson);
        await controller.addSymbolLayer(
          pacDotsSourceId,
          pacDotsLayerId,
          const SymbolLayerProperties(
            iconImage: 'pac-dot-icon',
            iconSize: 0.6,
            iconAnchor: 'bottom',
            iconPitchAlignment: 'viewport',
            iconAllowOverlap: true,
          ),
          minzoom: 15.0,
        );
        _isPacDotsLayerAdded = true;
      } else {
        await controller.setGeoJsonSource(pacDotsSourceId, geojson);
      }
    } catch (e) {
      debugPrint("Erreur affichage pac-dots : $e");
    }
  }

  Future<void> updatePacDots(List<ll.LatLng> remainingDots) async {
    if (!_isPacDotsLayerAdded) return;
    try {
      await controller.setGeoJsonSource(
        pacDotsSourceId,
        GeoUtils.pacDotsToGeoJson(remainingDots),
      );
    } catch (e) {
      debugPrint("Erreur mise à jour pac-dots : $e");
    }
  }

  Future<void> clearPacDots() async {
    if (!_isPacDotsLayerAdded) return;
    try {
      await controller.removeLayer(pacDotsLayerId);
      await controller.removeSource(pacDotsSourceId);
    } catch (e) {
      debugPrint("Erreur suppression pac-dots : $e");
    } finally {
      _isPacDotsLayerAdded = false;
    }
  }

  // ---------------------------------------------------------------------------
  // 3. ZONE DE DÉPART (DISQUE BICOLORE)
  // ---------------------------------------------------------------------------

  Future<void> displayStartGroundZone(LatLng start, {required bool isLoop}) async {
    // Bicolore vert/rouge si boucle, cercle vert uni sinon
    final geojson = isLoop
        ? GeoUtils.createHalfCirclesGeoJson(start, 5.0)
        : GeoUtils.createCircleGeoJson(start, 5.0, colorHex: '#4CAF50'); // Vert uni

    try {
      if (!_isStartGroundZoneAdded) {
        await controller.addGeoJsonSource(startZoneSourceId, geojson);
        await controller.addFillLayer(
          startZoneSourceId,
          startZoneFillId,
          const FillLayerProperties(
            fillColor: ['get', 'color'],
            fillOpacity: 0.35,
          ),
        );
        await controller.addLineLayer(
          startZoneSourceId,
          startZoneLineId,
          const LineLayerProperties(
            lineColor: '#FFFFFF',
            lineWidth: 2.0,
            lineOpacity: 0.7,
          ),
        );
        _isStartGroundZoneAdded = true;
      } else {
        await controller.setGeoJsonSource(startZoneSourceId, geojson);
      }
    } catch (e) {
      debugPrint("Erreur affichage zone de départ : $e");
    }
  }

  Future<void> clearStartGroundZone() async {
    if (!_isStartGroundZoneAdded) return;
    try {
      await controller.removeLayer(startZoneLineId);
      await controller.removeLayer(startZoneFillId);
      await controller.removeSource(startZoneSourceId);
    } catch (e) {
      debugPrint("Erreur suppression zone départ : $e");
    } finally {
      _isStartGroundZoneAdded = false;
    }
  }

  // ---------------------------------------------------------------------------
  // 4. MARQUEURS D'ARRIVÉE & POIs
  // ---------------------------------------------------------------------------

  bool _isLoopTrack(List<LatLng> coords) {
    if (coords.length < 2) return false;
    final start = coords.first;
    final end = coords.last;
    final d = Geolocator.distanceBetween(
      start.latitude,
      start.longitude,
      end.latitude,
      end.longitude,
    );
    return d < 30.0;
  }

  Future<void> addStartAndEndMarkers(List<LatLng> coords) async {
    if (coords.isEmpty || _isLoopTrack(coords)) return;

    final end = coords.last;
    if (_finishSymbol != null) {
      try {
        await controller.removeSymbol(_finishSymbol!);
      } catch (_) {}
    }

    _finishSymbol = await controller.addSymbol(
      SymbolOptions(
        geometry: LatLng(end.latitude, end.longitude),
        iconImage: 'track-flag',
        iconColor: '#F44336',
        iconSize: 0.8,
        iconAnchor: 'bottom',
      ),
    );
  }

  Future<void> clearStartAndEndMarkers() async {
    if (_finishSymbol == null) return;
    try {
      await controller.removeSymbol(_finishSymbol!);
    } catch (_) {}
    _finishSymbol = null;
  }

  Future<void> displayPois(List<dynamic> pois) async {
    await controller.clearSymbols();

    for (final poi in pois) {
      await controller.addSymbol(
        SymbolOptions(
          geometry: LatLng(poi.position.latitude, poi.position.longitude),
          iconImage: 'custom-marker',
          iconSize: 0.8,
          iconAnchor: 'bottom',
        ),
        {
          'id': poi.id,
          'title': poi.name,
          'type': poi.type,
          'description': poi.description,
        },
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 5. LIGNE D'APPROCHE EN POINTILLÉS
  // ---------------------------------------------------------------------------

  Future<void> updateApproachLine(ll.LatLng userPos, ll.LatLng startPos) async {
    final geojson = {
      "type": "FeatureCollection",
      "features": [
        {
          "type": "Feature",
          "geometry": {
            "type": "LineString",
            "coordinates": [
              [userPos.longitude, userPos.latitude],
              [startPos.longitude, startPos.latitude],
            ],
          },
        },
      ],
    };

    try {
      if (!_isApproachLayerAdded) {
        await controller.addGeoJsonSource(approachSourceId, geojson);
        await controller.addLineLayer(
          approachSourceId,
          approachLayerId,
          const LineLayerProperties(
            lineColor: '#FF9800',
            lineWidth: 3.5,
            lineDasharray: [2, 2],
            lineOpacity: 0.9,
          ),
        );
        _isApproachLayerAdded = true;
      } else {
        await controller.setGeoJsonSource(approachSourceId, geojson);
      }
    } catch (e) {
      debugPrint("Erreur mise à jour ligne d'approche : $e");
    }
  }

  Future<void> clearApproachLine() async {
    if (!_isApproachLayerAdded) return;
    try {
      await controller.removeLayer(approachLayerId);
      await controller.removeSource(approachSourceId);
    } catch (e) {
      debugPrint("Erreur suppression ligne approche : $e");
    } finally {
      _isApproachLayerAdded = false;
    }
  }
}