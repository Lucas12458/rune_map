import 'package:latlong2/latlong.dart' as ll;

enum EnemyType {
  earth,
  ether,
  fire,
  water,
}

class Enemy {
  final String id;
  final EnemyType type;
  final ll.LatLng position;
  final double detectionRadius; // en mètres, ex: 15.0

  Enemy({
    required this.id,
    required this.type,
    required this.position,
    this.detectionRadius = 15.0,
  });

  String get iconName {
    switch (type) {
      case EnemyType.earth:
        return 'enemy-earth-icon';
      case EnemyType.ether:
        return 'enemy-ether-icon';
      case EnemyType.fire:
        return 'enemy-fire-icon';
      case EnemyType.water:
        return 'enemy-water-icon';
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'latitude': position.latitude,
    'longitude': position.longitude,
  };
}
