import 'package:latlong2/latlong.dart';

/// Modèle représentant un point d'intérêt (POI) récupéré depuis l'API.
class PointOfInterest {

  /// Identifiant unique du POI
  final int id;

  /// Nom du lieu
  final String name;

  /// Catégorie ou type de POI
  final String type;

  /// Description optionnelle du lieu
  final String? description;

  /// Coordonnées géographiques (latitude, longitude)
  final LatLng position;

  PointOfInterest({
    required this.id,
    required this.name,
    required this.type,
    this.description,
    required this.position,
  });

  /// Factory créant un PointOfInterest à partir d'un objet JSON distant
  factory PointOfInterest.fromJson(Map<String, dynamic> json) {
    final rawPos = json['position'] as List<dynamic>;
    final position = LatLng(
      (rawPos[1] as num).toDouble(), // Index 1 = latitude
      (rawPos[0] as num).toDouble(), // Index 0 = longitude
    );

    return PointOfInterest(
      id: json['id'] as int,
      name: json['name'] as String,
      type: json['type'] as String,
      description: json['description'] as String?,
      position: position,
    );
  }
}
