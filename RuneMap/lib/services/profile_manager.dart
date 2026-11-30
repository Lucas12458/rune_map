import 'package:flutter/foundation.dart';
import 'package:runemap/features/achievement/controller/achievement_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';



/// Gestionnaire du profil du joueur et de sa progression (XP, niveaux,
/// statistiques de terrain : parcours, distance, runes et ennemis vaincus).
/// Synchronise les données en local (SharedPreferences) et avec le backend distant.
class ProfileManager extends ChangeNotifier {
  static const _keyXp = 'local_user_xp';
  static const _keyLevel = 'local_user_level';

  final ApiService _apiService = ApiService();

  int _xp = 0;
  int _level = 1;

  int _totalCompletedTracks = 0;
  double _totalDistanceMeters = 0.0;
  int _totalPelletsEaten = 0;
  int _totalEnemiesKilled = 0;

  int get xp => _xp;
  int get level => _level;
  int get totalCompletedTracks => _totalCompletedTracks;
  int get totalPelletsEaten => _totalPelletsEaten;
  double get totalDistanceMeters => _totalDistanceMeters;
  int get totalEnemiesKilled => _totalEnemiesKilled;

  /// Charge les données locales au démarrage du jeu
  Future<void> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    _xp = prefs.getInt(_keyXp) ?? 0;
    _level = prefs.getInt(_keyLevel) ?? 1;
    _totalCompletedTracks = prefs.getInt('total_completed_tracks') ?? 0;
    _totalDistanceMeters = prefs.getDouble('total_distance_meters') ?? 0.0;
    _totalPelletsEaten = prefs.getInt('total_pellets_eaten') ?? 0;
    _totalEnemiesKilled = prefs.getInt('total_enemies_killed') ?? 0;

    notifyListeners();

    // Si l'utilisateur est déjà connecté, synchronise son profil distant
    if (await _apiService.isAuthenticated()) {
      await refreshProfileFromBackend();
    }
  }

  /// Récupère les données à jour depuis le serveur
  Future<void> refreshProfileFromBackend() async {
    try {
      final remoteProfile = await _apiService.getMyProfile();
      final remoteAchievement = await _apiService.getMyAchievements();
      final achievementManager = AchievementManager();
      if (remoteProfile != null) {
        final remoteXp = remoteProfile['xp'] as int? ?? 0;
        final remoteLevel = remoteProfile['level'] as int? ?? 1;
        if(remoteAchievement != null){
          for (final achievement in remoteAchievement) {
              final achievementId = achievement['achievement_id'] as String?;
              if (achievementId != null) {
                achievementManager.unlockAchievementById(achievementId, this);

              }


            }
        }

        // Conserve la valeur la plus avancée entre local et distant
        if (remoteXp > _xp) {
          _xp = remoteXp;
          _level = remoteLevel;

          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt(_keyXp, _xp);
          await prefs.setInt(_keyLevel, _level);
          notifyListeners();
        } else if (_xp > remoteXp) {
          // Le joueur a progressé hors-ligne, on pousse les stats locales vers le serveur
          await _apiService.updateMyProfile(xp: _xp, level: _level);
        }
      }

      // Récupère et synchronise les statistiques de terrain depuis le serveur
      final remoteStats = await _apiService.getMyStats();
      final prefs = await SharedPreferences.getInstance();

      if (remoteStats != null) {
        final remoteCompletedTracks = remoteStats['total_completed_tracks'] as int? ?? 0;
        final remoteDistanceMeters = (remoteStats['total_distance_meters'] as num?)?.toDouble() ?? 0.0;
        final remotePelletsEaten = remoteStats['total_pellets_eaten'] as int? ?? 0;
        final remoteEnemiesKilled = remoteStats['total_enemies_killed'] as int? ?? 0;

        // Si le serveur a des stats plus avancées, on les adopte en local
        if (remoteCompletedTracks > _totalCompletedTracks ||
            remoteDistanceMeters > _totalDistanceMeters ||
            remotePelletsEaten > _totalPelletsEaten ||
            remoteEnemiesKilled > _totalEnemiesKilled) {
          _totalCompletedTracks = remoteCompletedTracks;
          _totalDistanceMeters = remoteDistanceMeters;
          _totalPelletsEaten = remotePelletsEaten;
          _totalEnemiesKilled = remoteEnemiesKilled;

          await prefs.setInt('total_completed_tracks', _totalCompletedTracks);
          await prefs.setDouble('total_distance_meters', _totalDistanceMeters);
          await prefs.setInt('total_pellets_eaten', _totalPelletsEaten);
          await prefs.setInt('total_enemies_killed', _totalEnemiesKilled);
          notifyListeners();
        } else {
          // Sinon, on pousse les stats locales vers le serveur
          await _apiService.syncMyStats(
            totalCompletedTracks: _totalCompletedTracks,
            totalDistanceMeters: _totalDistanceMeters,
            totalPelletsEaten: _totalPelletsEaten,
            totalEnemiesKilled: _totalEnemiesKilled,
          );
        }
      } else {
        await _apiService.syncMyStats(
          totalCompletedTracks: _totalCompletedTracks,
          totalDistanceMeters: _totalDistanceMeters,
          totalPelletsEaten: _totalPelletsEaten,
          totalEnemiesKilled: _totalEnemiesKilled,
        );
      }
    } catch (_) {
      // Échec silencieux si pas de réseau
    }
  }

  int _calculateLevel(int totalXp) {
    int level = 1;
    int xpNeededForNext = 50; // 50 XP pour passer du niveau 1 au niveau 2 (très simple pour débuter)
    int accumulatedXp = 0;

    while (totalXp >= accumulatedXp + xpNeededForNext) {
      accumulatedXp += xpNeededForNext;
      level++;
      xpNeededForNext += 50; // L'XP requis augmente de 50 à chaque niveau suivant
    }
    return level;
  }

  /// Ajoute de l'XP après avoir mangé des pac-gommes ou terminé un tracé
  Future<void> addXp(int gainedXp) async {
    _xp += gainedXp;
    _level = _calculateLevel(_xp);

    // 1. Sauvegarde locale immédiate (fonctionne 100% hors-ligne)
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyXp, _xp);
    await prefs.setInt(_keyLevel, _level);
    notifyListeners();

    // 2. Synchronisation en tâche de fond si connecté
    if (await _apiService.isAuthenticated()) {
      try {
        await _apiService.updateMyProfile(xp: _xp, level: _level);
      } catch (_) {
        // Hors-ligne : les données restent intactes en local
      }
    }
  }

  /// Retourne l'XP total cumulé requis pour atteindre un niveau donné
  int getXpRequiredForLevel(int targetLevel) {
    int totalXp = 0;
    int xpForLevel = 50;
    for (int l = 1; l < targetLevel; l++) {
      totalXp += xpForLevel;
      xpForLevel += 50;
    }
    return totalXp;
  }

  /// Retourne l'XP requis pour compléter le niveau actuel
  int getXpNeededForNextLevel() {
    return 50 * _level;
  }

  /// Retourne un Map avec l'XP dans le niveau actuel, l'XP requis et le ratio de progression [0.0, 1.0]
  Map<String, dynamic> getLevelProgress() {
    final currentLevelStartXp = getXpRequiredForLevel(_level);
    final xpNeeded = getXpNeededForNextLevel();
    final xpInCurrentLevel = (_xp - currentLevelStartXp).clamp(0, xpNeeded);
    final progress = (xpInCurrentLevel / xpNeeded).clamp(0.0, 1.0);

    return {
      'xpInCurrentLevel': xpInCurrentLevel,
      'xpNeeded': xpNeeded,
      'remainingXp': xpNeeded - xpInCurrentLevel,
      'progress': progress,
    };
  }

  String get formattedDistance {
    if (totalDistanceMeters < 1000) {
      return '${totalDistanceMeters.round()} m';
    }
    return '${(totalDistanceMeters / 1000).toStringAsFixed(2)} km';
  }

  /// Enregistre un parcours terminé et met à jour les statistiques en temps réel
  Future<void> recordCompletedTrack(double sessionDistanceMeters, int sessionPelletsEaten) async {
    _totalCompletedTracks++;
    _totalDistanceMeters += sessionDistanceMeters;
    _totalPelletsEaten += sessionPelletsEaten;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('total_completed_tracks', _totalCompletedTracks);
    await prefs.setDouble('total_distance_meters', _totalDistanceMeters);
    await prefs.setInt('total_pellets_eaten', _totalPelletsEaten);

    notifyListeners();

    if (await _apiService.isAuthenticated()) {
      try {
        await _apiService.syncMyStats(
          totalCompletedTracks: _totalCompletedTracks,
          totalDistanceMeters: _totalDistanceMeters,
          totalPelletsEaten: _totalPelletsEaten,
          totalEnemiesKilled: _totalEnemiesKilled,
        );
      } catch (_) {}
    }
  }

  /// Enregistre un ennemi vaincu et met à jour les statistiques en temps réel
  Future<void> recordEnemyKilled() async {
    _totalEnemiesKilled++;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('total_enemies_killed', _totalEnemiesKilled);

    notifyListeners();

    if (await _apiService.isAuthenticated()) {
      try {
        await _apiService.syncMyStats(
          totalCompletedTracks: _totalCompletedTracks,
          totalDistanceMeters: _totalDistanceMeters,
          totalPelletsEaten: _totalPelletsEaten,
          totalEnemiesKilled: _totalEnemiesKilled,
        );
      } catch (_) {}
    }
  }

}