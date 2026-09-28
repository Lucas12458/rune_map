import 'dart:math' as math;
import 'package:maplibre_gl/maplibre_gl.dart';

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

}
