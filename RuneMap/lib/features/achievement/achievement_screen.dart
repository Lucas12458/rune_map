import 'package:flutter/material.dart';
import 'package:runemap/features/achievement/controller/achievement_manager.dart';

import '../../models/achievement.dart';
import '../../services/profile_manager.dart';
import '../../theme/theme_controller.dart';
import '../user/user_screen.dart';

/// Écran listant les succès (achievements) débloqués et verrouillés du joueur.
class AchievementScreen extends StatefulWidget {
  final ProfileManager profileManager;

  const AchievementScreen({super.key, required this.profileManager});

  @override
  State<AchievementScreen> createState() => _AchievementScreenState();
}

class _AchievementScreenState extends State<AchievementScreen> {
  late final AchievementManager _achievementManager;

  @override
  void initState() {
    super.initState();
    _achievementManager = AchievementManager();
    _achievementManager.loadAchievements();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _achievementManager.loadAchievements();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Exploits',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.wb_sunny_outlined
                  : Icons.nightlight_round,
            ),
            onPressed: () => ThemeController.toggleTheme(context),
          ),
          IconButton(
            icon: Icon(Icons.person_outline_rounded, color: Theme.of(context).colorScheme.onSurface),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => UserScreen(profileManager: widget.profileManager),
                ),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _achievementManager,
        builder: (context, _) {
          final achievements = _achievementManager.achievements;

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
            ),
            itemCount: achievements.length,
            itemBuilder: (context, index) {
              final badge = achievements[index];
              final unlocked = badge.isUnlocked;
              final currentProgress = _achievementManager.getCurrentProgress(badge);
              final progressRatio = (currentProgress / badge.targetValue).clamp(0.0, 1.0);

              String progressText;
              if (badge.type == AchievementType.distanceTotal) {
                final currentKm = (currentProgress.toDouble() / 1000).toStringAsFixed(1);
                final targetKm = (badge.targetValue.toDouble() / 1000).toStringAsFixed(1);
                progressText = "$currentKm / $targetKm km";
              } else {
                progressText = "$currentProgress / ${badge.targetValue}";
              }

              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: unlocked
                        ? Theme.of(context).colorScheme.secondary
                        : Theme.of(context).colorScheme.outline,
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        badge.icon,
                        color: unlocked
                            ? Theme.of(context).colorScheme.secondary
                            : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                        size: 28,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        badge.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        badge.description,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                          fontSize: 9.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progressRatio.toDouble(),
                          minHeight: 5,
                          backgroundColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                          color: unlocked
                              ? Theme.of(context).colorScheme.secondary
                              : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        progressText,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${badge.rewardXp} XP',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
