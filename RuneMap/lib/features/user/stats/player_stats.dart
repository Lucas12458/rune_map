
import 'package:shared_preferences/shared_preferences.dart';

class PlayerStats {
  final int totalCompletedTracks;
  final double totalDistanceMeters;
  final int totalPelletsEaten;
  final int totalEnemiesKilled;

  const PlayerStats({
    required this.totalCompletedTracks,
    required this.totalDistanceMeters,
    required this.totalPelletsEaten,
    required this.totalEnemiesKilled,
  });

  static Future<PlayerStats> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return PlayerStats(
      totalCompletedTracks: prefs.getInt('total_completed_tracks') ?? 0,
      totalDistanceMeters: prefs.getDouble('total_distance_meters') ?? 0.0,
      totalPelletsEaten: prefs.getInt('total_pellets_eaten') ?? 0,
      totalEnemiesKilled: prefs.getInt('total_enemies_killed') ?? 0,
    );
  }

  String get formattedDistance {
    if (totalDistanceMeters < 1000) {
      return '${totalDistanceMeters.round()} m';
    }
    return '${(totalDistanceMeters / 1000).toStringAsFixed(2)} km';
  }
}