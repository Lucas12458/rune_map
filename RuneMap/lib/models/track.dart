import 'package:latlong2/latlong.dart';

class Track{
  final int id;
  final String title;
  final String? description;
  final int rewardXp;
  final LatLng startPoint;
  final LatLng endPoint;
  final List<LatLng>? routeGeometry;
  final double? distanceMeters;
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
    this.durationMinutes
  });



  factory Track.fromJson(Map<String, dynamic> json){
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