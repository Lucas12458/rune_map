import 'package:latlong2/latlong.dart';

/// Modèle représentant un parcours (track) proposé à l'utilisateur.
class Track {

  /// Identifiant unique du parcours
  final int id;

  /// Titre du parcours
  final String title;

  /// Description optionnelle
  final String? description;

  /// Récompense en XP octroyée à la fin du parcours
  final int rewardXp;

  /// Point de départ du parcours (latitude, longitude)
  final LatLng startPoint;

  /// Point d'arrivée du parcours (latitude, longitude)
  final LatLng endPoint;

  /// Liste des points géographiques formant la géométrie du tracé
  final List<LatLng>? routeGeometry;

  /// Distance totale du parcours en mètres
  final double? distanceMeters;

  /// Durée estimée du parcours en minutes
  final int? durationMinutes;

  Track({
    required this.id,
    required this.title,
    this.description,
    required this.rewardXp,
    required this.startPoint,
    required this.endPoint,
    this.routeGeometry,
    this.distanceMeters,
    this.durationMinutes,
  });

  /// Factory créant un Track à partir d'un objet JSON distant
  factory Track.fromJson(Map<String, dynamic> json) {
    final rawStart = json['start_point'] as List<dynamic>;
    final startPoint = LatLng(
      (rawStart[1] as num).toDouble(), // Index 1 = latitude
      (rawStart[0] as num).toDouble(), // Index 0 = longitude
    );

    final rawEnd = json['end_point'] as List<dynamic>;
    final endPoint = LatLng(
      (rawEnd[1] as num).toDouble(), // Index 1 = latitude
      (rawEnd[0] as num).toDouble(), // Index 0 = longitude
    );

    final rawRoute = json['route_geometry'] as List<dynamic>?;
    List<LatLng>? routeGeometry;

    if (rawRoute != null) {
      routeGeometry = rawRoute.map((point) {
        final coords = point as List<dynamic>;
        return LatLng(
          (coords[1] as num).toDouble(), // Latitude
          (coords[0] as num).toDouble(), // Longitude
        );
      }).toList();
    }

    return Track(
      id: json['id'] as int,
      title: json['title'] as String,
      description: json['description'] as String?,
      rewardXp: json['reward_xp'] as int,
      startPoint: startPoint,
      endPoint: endPoint,
      routeGeometry: routeGeometry,
      distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
      durationMinutes: json['estimated_duration_minutes'] as int?,
    );
  }
}
