import 'package:latlong2/latlong.dart' as ll;

/// Types élémentaires des esprits/ennemis rencontrés sur la carte.
enum EnemyType {
  earth,
  ether,
  fire,
  water,
}

/// Modèle représentant un ennemi positionné sur la carte interactive.
class Enemy {

  /// Identifiant unique de l'ennemi
  final String id;

  /// Type élémentaire de l'ennemi
  final EnemyType type;

  /// Coordonnées géographiques de l'ennemi (latitude, longitude)
  final ll.LatLng position;

  /// Rayon de détection/rencontre en mètres (ex: 15.0 m)
  final double detectionRadius;

  Enemy({
    required this.id,
    required this.type,
    required this.position,
    this.detectionRadius = 15.0,
  });

  /// Nom de l'icône graphique associée selon le type d'ennemi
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

  /// Convertit l'ennemi en format JSON
  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'latitude': position.latitude,
    'longitude': position.longitude,
  };
}
