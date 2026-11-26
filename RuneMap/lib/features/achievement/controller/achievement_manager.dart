// lib/services/achievement_manager.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../models/achievement.dart';
import '../../../services/profile_manager.dart';
import '../../../services/api_service.dart';

class AchievementManager extends ChangeNotifier {
  static final AchievementManager _instance = AchievementManager._internal();
  factory AchievementManager() => _instance;
  AchievementManager._internal();

  static const _storageKey = 'unlocked_achievements';
  final ApiService _apiService = ApiService();

  final List<Achievement> achievements = [
    // Parcours terminés
    Achievement(
      id: 'first_track',
      title: 'Premier Circuit',
      description: 'Terminer un premier parcours GPS.',
      icon: Icons.flag_rounded,
      type: AchievementType.tracksCompleted,
      targetValue: 1,
      rewardXp: 100,
    ),
    Achievement(
      id: 'ten_tracks',
      title: 'Arpenteur Urbain',
      description: 'Terminer 10 parcours GPS.',
      icon: Icons.map_rounded,
      type: AchievementType.tracksCompleted,
      targetValue: 10,
      rewardXp: 500,
    ),

    // Distance cumulée
    Achievement(
      id: 'distance_5k',
      title: 'Courte Foulée',
      description: 'Parcourir au moins 5 km au total.',
      icon: Icons.directions_walk_rounded,
      type: AchievementType.distanceTotal,
      targetValue: 5000,
      rewardXp: 150,
    ),
    Achievement(
      id: 'distance_42k',
      title: 'Le Grand Périple',
      description: 'Parcourir au moins 42 km au total.',
      icon: Icons.directions_run_rounded,
      type: AchievementType.distanceTotal,
      targetValue: 42000,
      rewardXp: 420,
    ),

    // Pastilles / Objets collectés
    Achievement(
      id: 'pellet_hoarder_50',
      title: 'Chasseur d\'Orbes',
      description: 'Collecter 50 pastilles au total.',
      icon: Icons.adjust_rounded,
      type: AchievementType.pelletsEaten,
      targetValue: 50,
      rewardXp: 75,
    ),
    Achievement(
      id: 'pellet_hoarder_100',
      title: 'Grand Nettoyage',
      description: 'Collecter 100 pastilles au total.',
      icon: Icons.stars_rounded,
      type: AchievementType.pelletsEaten,
      targetValue: 100,
      rewardXp: 100,
    ),

    Achievement(
        id: 'enemy_killer_5',
        title: 'Pacificateur',
        description: 'Battre 5 ennemis',
        icon: Icons.bug_report_outlined,
        type: AchievementType.enemiesKilled,
        targetValue: 5,
        rewardXp: 50,
    ),
    Achievement(
      id: 'enemy_killer_25',
      title: 'Gardien de Zone',
      description: 'Battre 25 ennemis',
      icon: Icons.bug_report_rounded,
      type: AchievementType.enemiesKilled,
      targetValue: 25,
      rewardXp: 100,
    ),

    Achievement(
      id: 'enemy_killer_100',
      title: 'Fléau des Esprits',
      description: 'Battre 100 ennemis',
      icon: Icons.pest_control,
      type: AchievementType.enemiesKilled,
      targetValue: 100,
      rewardXp: 250,
    ),

  ];

  int totalCompletedTracks = 0;
  double totalDistanceMeters = 0.0;
  int totalPelletsEaten = 0;
  int totalEnemiesKilled = 0;

  num getCurrentProgress(Achievement achievement) {
    switch (achievement.type) {
      case AchievementType.tracksCompleted:
        return totalCompletedTracks;
      case AchievementType.distanceTotal:
        return totalDistanceMeters;
      case AchievementType.pelletsEaten:
        return totalPelletsEaten;
      case AchievementType.enemiesKilled:
        return totalEnemiesKilled;

    }
  }

  Future<void> loadAchievements() async {
    final prefs = await SharedPreferences.getInstance();
    totalCompletedTracks = prefs.getInt('total_completed_tracks') ?? 0;
    totalDistanceMeters = prefs.getDouble('total_distance_meters') ?? 0.0;
    totalPelletsEaten = prefs.getInt('total_pellets_eaten') ?? 0;
    totalEnemiesKilled = prefs.getInt('total_enemies_killed') ?? 0;

    final rawData = prefs.getString(_storageKey);
    if (rawData != null) {
      final Map<String, dynamic> unlockedMap = jsonDecode(rawData);
      for (final a in achievements) {
        if (unlockedMap.containsKey(a.id)) {
          a.isUnlocked = true;
          final dateStr = unlockedMap[a.id];
          if (dateStr != null) a.unlockedAt = DateTime.tryParse(dateStr);
        }
      }
    }
    notifyListeners();
  }

  void unlockAchievementById(String id,ProfileManager profileManager) async {
    for(final a in achievements) {
        if(id != a.id) continue;
        a.unlock();
        await _save();
        notifyListeners();
      }
    }





  /// Évalue les conditions et débloque les badges correspondants
  Future<List<Achievement>> evaluateAchievements({
    required int totalCompletedTracks,
    required double totalDistanceMeters,
    required int totalPelletsEaten,
    required int totalEnemiesKilled,
    required ProfileManager profileManager,
  }) async {
    final List<Achievement> newlyUnlocked = [];

    for (final a in achievements) {
      if (a.isUnlocked) continue;

      bool conditionMet = false;
      switch (a.type) {
        case AchievementType.tracksCompleted:
          conditionMet = totalCompletedTracks >= a.targetValue;
          break;
        case AchievementType.distanceTotal:
          conditionMet = totalDistanceMeters >= a.targetValue;
          break;
        case AchievementType.pelletsEaten:
          conditionMet = totalPelletsEaten >= a.targetValue;
          break;

        case AchievementType.enemiesKilled:
          conditionMet = totalEnemiesKilled >= a.targetValue;
          break;
      }

      if (conditionMet) {
        a.unlock();
        newlyUnlocked.add(a);
        profileManager.addXp(a.rewardXp);
      }
    }

    if (newlyUnlocked.isNotEmpty) {
      await _save();
      notifyListeners();

      if (await _apiService.isAuthenticated()) {
        try {
          final payload = newlyUnlocked.map((a) => {
            'achievement_id': a.id,
            'unlocked_at': a.unlockedAt?.toIso8601String(),
          }).toList();
          await _apiService.bulkUnlockMyAchievements(payload);
        } catch (e) {
          debugPrint("Erreur synchronisation achievements: $e");
        }
      }
    }

    return newlyUnlocked;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, String?> map = {
      for (final a in achievements)
        if (a.isUnlocked) a.id: a.unlockedAt?.toIso8601String(),
    };
    await prefs.setString(_storageKey, jsonEncode(map));
  }

  /// Enregistre un parcours terminé, cumule les statistiques et évalue les succès
  Future<List<Achievement>> evaluateCompletedTrack({
    required double sessionDistanceMeters,
    required int sessionPelletsEaten,
    required ProfileManager profileManager,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    totalCompletedTracks = (prefs.getInt('total_completed_tracks') ?? 0) + 1;
    totalDistanceMeters = (prefs.getDouble('total_distance_meters') ?? 0.0) + sessionDistanceMeters;
    totalPelletsEaten = (prefs.getInt('total_pellets_eaten') ?? 0) + sessionPelletsEaten;

    await prefs.setInt('total_completed_tracks', totalCompletedTracks);
    await prefs.setDouble('total_distance_meters', totalDistanceMeters);
    await prefs.setInt('total_pellets_eaten', totalPelletsEaten);

    return evaluateAchievements(
      totalCompletedTracks: totalCompletedTracks,
      totalDistanceMeters: totalDistanceMeters,
      totalPelletsEaten: totalPelletsEaten,
      totalEnemiesKilled: totalEnemiesKilled,
      profileManager: profileManager,
    );
  }

  /// Enregistre la défaite d'un ennemi, incrémente le compteur et évalue les succès
  Future<List<Achievement>> evaluateEnemyKilled({
    required ProfileManager profileManager,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    totalEnemiesKilled = (prefs.getInt('total_enemies_killed') ?? 0) + 1;
    await prefs.setInt('total_enemies_killed', totalEnemiesKilled);

    return evaluateAchievements(
      totalCompletedTracks: totalCompletedTracks,
      totalDistanceMeters: totalDistanceMeters,
      totalPelletsEaten: totalPelletsEaten,
      totalEnemiesKilled: totalEnemiesKilled,
      profileManager: profileManager,
    );
  }
}