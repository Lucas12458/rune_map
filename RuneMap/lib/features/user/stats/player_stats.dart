import 'package:shared_preferences/shared_preferences.dart';

/// Modèle représentant les statistiques de terrain cumulées du joueur.
class PlayerStats {

  /// Nombre total de parcours terminés
  final int totalCompletedTracks;

  /// Distance totale parcourue en mètres
  final double totalDistanceMeters;

  /// Nombre total de runes/gommes absorbées
  final int totalPelletsEaten;

  /// Nombre total d'esprits/ennemis vaincus
  final int totalEnemiesKilled;

  const PlayerStats({
    required this.totalCompletedTracks,
    required this.totalDistanceMeters,
    required this.totalPelletsEaten,
    required this.totalEnemiesKilled,
  });

  /// Charge les statistiques sauvegardées depuis les préférences locales (SharedPreferences)
  static Future<PlayerStats> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return PlayerStats(
      totalCompletedTracks: prefs.getInt('total_completed_tracks') ?? 0,
      totalDistanceMeters: prefs.getDouble('total_distance_meters') ?? 0.0,
      totalPelletsEaten: prefs.getInt('total_pellets_eaten') ?? 0,
      totalEnemiesKilled: prefs.getInt('total_enemies_killed') ?? 0,
    );
  }

  /// Retourne la distance formatée en mètres (m) ou en kilomètres (km)
  String get formattedDistance {
    if (totalDistanceMeters < 1000) {
      return '${totalDistanceMeters.round()} m';
    }
    return '${(totalDistanceMeters / 1000).toStringAsFixed(2)} km';
  }
}
