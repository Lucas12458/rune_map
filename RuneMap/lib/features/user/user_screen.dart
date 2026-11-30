import 'package:flutter/material.dart';
import 'package:runemap/features/user/stats/widgets/StatCard.dart';
import '../../screens/login_screen.dart';
import '../../services/api_service.dart';
import '../../services/profile_manager.dart';
import '../../theme/theme_controller.dart';


/// Écran du profil joueur affichant l'XP, les niveaux, les statistiques de terrain et la synchronisation cloud.
class UserScreen extends StatefulWidget {
  final ProfileManager profileManager;

  const UserScreen({
    super.key,
    required this.profileManager,
  });

  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  final ApiService _apiService = ApiService();

  bool _isLoggedIn = false;
  bool _isSyncing = false;
  Map<String, dynamic>? _remoteProfile;

  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    final authed = await _apiService.isAuthenticated();
    if (!mounted) return;

    setState(() => _isLoggedIn = authed);

    if (authed) {
      final profile = await _apiService.getMyProfile();
      if (!mounted) return;
      setState(() => _remoteProfile = profile);
    }
  }

  Future<void> _handleSync() async {
    setState(() => _isSyncing = true);
    await widget.profileManager.refreshProfileFromBackend();
    await _checkAuthStatus();

    if (!mounted) return;
    setState(() => _isSyncing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text("Synchronisation terminée !"),
        backgroundColor: Theme.of(context).colorScheme.secondary,
      ),
    );
  }

  Future<void> _handleLogout() async {
    await _apiService.logout();
    if (!mounted) return;
    setState(() {
      _isLoggedIn = false;
      _remoteProfile = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Profil Joueur",
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5),
        ),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
            Theme.of(context).brightness == Brightness.dark
                ? Icons.wb_sunny_outlined
                : Icons.nightlight_round,
          ),
          onPressed: () => ThemeController.toggleTheme(context),
        ),],
      ),
      body: ListenableBuilder(
        listenable: widget.profileManager,
        builder: (context, _) {
          final xp = widget.profileManager.xp;
          final level = widget.profileManager.level;

          final levelProgress = widget.profileManager.getLevelProgress();
          final progress = levelProgress['progress'] as double;
          final remainingXp = levelProgress['remainingXp'] as int;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. En-tête Avatar & Identité
                Center(
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Theme.of(context).colorScheme.surface,
                          border: Border.all(color: Theme.of(context).colorScheme.secondary, width: 3),
                        ),
                        child: Icon(
                          Icons.sports_esports_rounded,
                          size: 48,
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.secondary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          "NIV. $level",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.surface,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  _isLoggedIn
                      ? (_remoteProfile?['username'] ?? 'Joueur')
                      : "Mode Invité (Hors-ligne)",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),

                if (_isLoggedIn && _remoteProfile?['email'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _remoteProfile!['email'],
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6), fontSize: 13),
                  ),
                ],

                const SizedBox(height: 28),

                // 2. Carte de Progression XP
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).colorScheme.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Expérience totale",
                            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
                          ),
                          Text(
                            "$xp XP",
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.secondary,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "$remainingXp XP avant le niveau ${level + 1}",
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7), fontSize: 12),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // 2.5. Section Statistiques de Terrain
                Text(
                  "Statistiques de terrain",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),

                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.4,
                  children: [
                    StatCard(
                      icon: Icons.flag_rounded,
                      label: "Parcours terminés",
                      value: "${widget.profileManager.totalCompletedTracks}",
                      accentColor: const Color(0xFF22C55E),
                    ),
                    StatCard(
                      icon: Icons.straighten_rounded,
                      label: "Distance parcourue",
                      value: widget.profileManager.formattedDistance,
                      accentColor: const Color(0xFF0EA5E9),
                    ),
                    StatCard(
                      icon: Icons.auto_awesome_rounded,
                      label: "Runes absorbées",
                      value: "${widget.profileManager.totalPelletsEaten}",
                      accentColor: Theme.of(context).colorScheme.secondary,
                    ),
                    StatCard(
                      icon: Icons.shield_rounded,
                      label: "Esprits scellés",
                      value: "${widget.profileManager.totalEnemiesKilled}",
                      accentColor: const Color(0xFFA855F7),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // 3. Section Synchronisation & Compte
                if (!_isLoggedIn) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          "Sauvegarde dans le Cloud",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Connecte-toi pour ne jamais perdre ta progression et retrouver tes scores.",
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7), fontSize: 13),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.secondary,
                            foregroundColor: Theme.of(context).colorScheme.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LoginScreen(
                                  onLoginSuccess: () {
                                    Navigator.of(context).pop();
                                    _checkAuthStatus();
                                    _handleSync();
                                  },
                                ),
                              ),
                            );
                          },
                          child: Text(
                            "SE CONNECTER / S'INSCRIRE",
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.surface,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      side: BorderSide(color: Theme.of(context).colorScheme.outline),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isSyncing ? null : _handleSync,
                    icon: _isSyncing
                        ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.onSurface),
                    )
                        : const Icon(Icons.sync_rounded),
                    label: Text(_isSyncing ? "Synchronisation..." : "Synchroniser maintenant"),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _handleLogout,
                    icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                    label: const Text(
                      "Se déconnecter",
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}