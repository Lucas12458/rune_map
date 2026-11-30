import 'package:flutter/material.dart';

/// Types d'objectifs de succès (achievements) déblocables par le joueur.
enum AchievementType {
  tracksCompleted,     // Parcours terminés
  distanceTotal,       // Distance cumulée parcourue
  pelletsEaten,        // Nombre total de runes/gommes absorbées
  enemiesKilled,       // Nombre total d'esprits/ennemis vaincus
}

/// Modèle représentant un succès déblocable avec ses récompenses et son état.
class Achievement {

  /// Identifiant unique du succès
  final String id;

  /// Titre affiché du succès
  final String title;

  /// Description des conditions d'obtention
  final String description;

  /// Icône associée au succès
  final IconData icon;

  /// Type de métrique évaluée
  final AchievementType type;

  /// Valeur cible à atteindre (ex: 1 parcours, 5000 mètres, 100 gommes)
  final num targetValue;

  /// Récompense en XP lors du déblocage
  final int rewardXp;

  /// Indique si le succès a été débloqué
  bool isUnlocked;

  /// Date et heure du déblocage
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

  /// Convertit le succès en format JSON pour la persistance locale
  Map<String, dynamic> toJson() => {
    'id': id,
    'isUnlocked': isUnlocked,
    'unlockedAt': unlockedAt?.toIso8601String(),
  };

  /// Marque le succès comme débloqué à l'instant présent
  void unlock() {
    isUnlocked = true;
    unlockedAt = DateTime.now();
  }
}
