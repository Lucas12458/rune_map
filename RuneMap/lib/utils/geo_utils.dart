import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart';
import '../models/enemy.dart';

/// Utilitaires géographiques pour le calcul de distances, de caps, de limites et de conversion GeoJSON.
class GeoUtils {

  static LatLngBounds calculateBounds(List<LatLng> points,{double padding = 0.005}) {
    if (points.isEmpty) {
      throw ArgumentError(
          'Impossible de calculer les limites d\'une liste vide.');
    }

    // 1. Initialisation avec le premier point
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    // 2. Parcours de tous les points pour trouver les extrêmes
    for (final point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }

    final paddedSouthwest = LatLng(
      math.max(-90.0, minLat - padding),
      math.max(-180.0, minLng - padding),
    );
    final paddedNortheast = LatLng(
      math.min(90.0, maxLat + padding),
      math.min(180.0, maxLng + padding),
    );

    // 3. Création de la boîte englobante MapLibre
    return LatLngBounds(
      southwest: paddedSouthwest,
      northeast: paddedNortheast,
    );
  }

  static double calculateBearing(LatLng start, LatLng next) {
    // 1. Conversion des degrés en radians
    final lat1 = start.latitude * (math.pi / 180.0);
    final lon1 = start.longitude * (math.pi / 180.0);
    final lat2 = next.latitude * (math.pi / 180.0);
    final lon2 = next.longitude * (math.pi / 180.0);

    final dLon = lon2 - lon1;

    // 2. Formule orthodromique
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

    // 3. Calcul de l'angle en radians puis conversion en degrés
    final radians = math.atan2(y, x);
    final degrees = radians * (180.0 / math.pi);

    // 4. Normalisation entre 0° et 360° pour MapLibre
    return (degrees + 360.0) % 360.0;
  }

  static LatLngBounds calculateBoundsFromCenter(
      double latitude,
      double longitude,
      double radiusInMeters,
      ) {
    const double metersPerDegree = 111111.0;

    final double deltaLat = radiusInMeters / metersPerDegree;
    final double latRad = latitude * math.pi / 180.0;
    final double deltaLng = radiusInMeters / (metersPerDegree * math.cos(latRad));

    final LatLng southwest = LatLng(
      latitude - deltaLat,
      longitude - deltaLng,
    );

    final LatLng northeast = LatLng(
      latitude + deltaLat,
      longitude + deltaLng,
    );

    return LatLngBounds(
      southwest: southwest,
      northeast: northeast,
    );
  }

  static Map<String, dynamic> createHalfCirclesGeoJson(LatLng center, double radiusMeters, {int points = 64}) {
    const earthRadius = 6378137.0;
    final lat = center.latitude * math.pi / 180.0;
    final lon = center.longitude * math.pi / 180.0;
    final d = radiusMeters / earthRadius;

    List<double> getPoint(double angleRad) {
      final ptLat = math.asin(
        math.sin(lat) * math.cos(d) + math.cos(lat) * math.sin(d) * math.cos(angleRad),
      );
      final ptLon = lon +
          math.atan2(
            math.sin(angleRad) * math.sin(d) * math.cos(lat),
            math.cos(d) - math.sin(lat) * math.sin(ptLat),
          );
      return [ptLon * 180.0 / math.pi, ptLat * 180.0 / math.pi];
    }

    final half = points ~/ 2;
    final greenCoords = <List<double>>[[center.longitude, center.latitude]];
    final redCoords = <List<double>>[[center.longitude, center.latitude]];

    // Moitié verte (Départ : 0° à 180°)
    for (int i = 0; i <= half; i++) {
      final angle = i * (2 * math.pi / points);
      greenCoords.add(getPoint(angle));
    }
    greenCoords.add([center.longitude, center.latitude]);

    // Moitié rouge (Arrivée : 180° à 360°)
    for (int i = half; i <= points; i++) {
      final angle = i * (2 * math.pi / points);
      redCoords.add(getPoint(angle));
    }
    redCoords.add([center.longitude, center.latitude]);

    return {
      "type": "FeatureCollection",
      "features": [
        {
          "type": "Feature",
          "properties": {"color": "#4CAF50"}, // Vert départ
          "geometry": {"type": "Polygon", "coordinates": [greenCoords]}
        },
        {
          "type": "Feature",
          "properties": {"color": "#F44336"}, // Rouge arrivée
          "geometry": {"type": "Polygon", "coordinates": [redCoords]}
        }
      ]
    };
  }

  static Map<String, dynamic> createCircleGeoJson(
      LatLng center,
      double radiusMeters, {
        String colorHex = '#4CAF50',
      }) {
    const int points = 32;
    final coords = <List<double>>[];
    const distance = ll.Distance();

    for (int i = 0; i <= points; i++) {
      final double bearing = (i * 360 / points);
      final pt = distance.offset(
        ll.LatLng(center.latitude, center.longitude),
        radiusMeters,
        bearing,
      );
      coords.add([pt.longitude, pt.latitude]);
    }

    return {
      "type": "FeatureCollection",
      "features": [
        {
          "type": "Feature",
          "geometry": {
            "type": "Polygon",
            "coordinates": [coords],
          },
          "properties": {
            "color": colorHex,
          },
        },
      ],
    };
  }

  static List<ll.LatLng> generateRuneDots(
      List<ll.LatLng> route, {
        double spacingMeters = 25.0,
      }) {
    if (route.length < 2 || spacingMeters <= 0) return [];

    final List<ll.LatLng> dots = [];
    double distanceCursor = 25.0; // Première bille à 25 m du départ

    for (int i = 0; i < route.length - 1; i++) {
      final p1 = route[i];
      final p2 = route[i + 1];

      final double segDist = Geolocator.distanceBetween(
        p1.latitude,
        p1.longitude,
        p2.latitude,
        p2.longitude,
      );

      // On saute les segments dégénérés (points identiques ou trop proches)
      if (segDist < 0.1) continue;

      // Tant que le curseur tombe sur ce segment
      while (distanceCursor <= segDist) {
        final double ratio = distanceCursor / segDist;

        // Interpolation linéaire entre p1 et p2
        final double dotLat = p1.latitude + ratio * (p2.latitude - p1.latitude);
        final double dotLon = p1.longitude + ratio * (p2.longitude - p1.longitude);

        dots.add(ll.LatLng(dotLat, dotLon));

        // On avance le curseur de la distance requise pour la prochaine pac-gomme
        distanceCursor += spacingMeters;
      }

      // On reporte l'excédent de distance sur le segment suivant
      distanceCursor -= segDist;
    }

    return dots;
  }

  static Map<String, dynamic> runeDotsToGeoJson(List<ll.LatLng> dots) {
    return {
      "type": "FeatureCollection",
      "features": dots.asMap().entries.map((entry) {
        final index = entry.key;
        final pt = entry.value;
        return {
          "type": "Feature",
          "id": index,
          "geometry": {
            "type": "Point",
            "coordinates": [pt.longitude, pt.latitude],
          },
          "properties": {
            "id": index,
          },
        };
      }).toList(),
    };
  }

  static List<Enemy> generateEnemies(ll.LatLng center, {int count = 15, double minRadiusMeters = 30.0, double maxRadiusMeters = 500.0}) {
    final List<Enemy> enemies = [];
    final random = math.Random();
    const distance = ll.Distance();

    for (int i = 0; i < count; i++) {
      final double radius = minRadiusMeters + random.nextDouble() * (maxRadiusMeters - minRadiusMeters);
      final double bearing = random.nextDouble() * 360.0;

      final ll.LatLng pos = distance.offset(center, radius, bearing);
      final EnemyType type = EnemyType.values[random.nextInt(EnemyType.values.length)];

      enemies.add(Enemy(
        id: 'enemy_$i',
        type: type,
        position: pos,
      ));
    }

    return enemies;
  }

  static Map<String, dynamic> enemiesToGeoJson(List<Enemy> enemies) {
    return {
      "type": "FeatureCollection",
      "features": enemies.map((enemy) {
        return {
          "type": "Feature",
          "id": enemy.id,
          "geometry": {
            "type": "Point",
            "coordinates": [enemy.position.longitude, enemy.position.latitude],
          },
          "properties": {
            "id": enemy.id,
            "type": enemy.type.name,
            "iconImage": enemy.iconName,
          },
        };
      }).toList(),
    };
  }

}
