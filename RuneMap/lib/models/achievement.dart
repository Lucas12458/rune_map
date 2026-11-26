import 'package:flutter/material.dart';

enum AchievementType {
  tracksCompleted,     // Premier parcours terminé
  distanceTotal,  // Distance cumulée (ex: 5 km, 10 km)
  pelletsEaten,   // Nombre total de gommes mangées
  enemiesKilled,
}

class Achievement {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final AchievementType type;
  final num targetValue; // ex: 1 parcours, 5000 mètres, 100 gommes
  final int rewardXp;
  bool isUnlocked;
  DateTime? unlockedAt;

  Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.type,
    required this.targetValue,
    this.rewardXp = 50,
    this.isUnlocked = false,
    this.unlockedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'isUnlocked': isUnlocked,
    'unlockedAt': unlockedAt?.toIso8601String(),
  };

  void unlock() {
    isUnlocked = true;
    unlockedAt = DateTime.now();
  }
}