import 'package:latlong2/latlong.dart';

class PointOfInterest {
  final int id;
  final String name;
  final String type;
  final String? description;
  final LatLng position;


  PointOfInterest({
    required this.id,
    required this.name,
    required this.type,
    this.description,
    required this.position
  });

  factory PointOfInterest.fromJson(Map<String, dynamic> json){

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
        position: position);
  }

}

