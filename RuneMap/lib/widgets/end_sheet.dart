import 'package:flutter/material.dart';

/// Bottom sheet modal affiché à la fin d'un parcours (score, durée, distance, XP gagné).
class EndSheet extends StatefulWidget {
  final int score;
  final Duration duration;
  final double distanceMeters;
  final VoidCallback onDismiss;

  const EndSheet({
    super.key,
    required this.score,
    required this.duration,
    required this.distanceMeters,
    required this.onDismiss,
  });

  /// Méthode statique utilitaire pour l'ouvrir proprement depuis n'importe où
  static Future<void> show(
      BuildContext context, {
        required int score,
        required Duration duration,
        required double distanceMeters,
        required VoidCallback onDismiss,
      }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: false, // Permet d'ajuster la hauteur ou d'utiliser DraggableScrollableSheet
      isDismissible: false,      // Empêche de fermer par inadvertance sans valider
      enableDrag: false,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => EndSheet(
        score: score,
        duration: duration,
        distanceMeters: distanceMeters,
        onDismiss: onDismiss,
      ),
    );
  }

  @override
  State<EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends State<EndSheet> {
  @override
  Widget build(BuildContext context) {
    final minutes = widget.duration.inMinutes;
    final seconds = widget.duration.inSeconds % 60;
    final distanceKm = (widget.distanceMeters / 1000).toStringAsFixed(2);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "Parcours Terminé !",
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 24),

          // Récapitulatif métriques
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMetric("Score", "${widget.score} pts", Icons.stars_rounded, Colors.amber),
              _buildMetric("Temps", "${minutes}m ${seconds}s", Icons.timer_outlined, Colors.lightBlueAccent),
              _buildMetric("Distance", "$distanceKm km", Icons.straighten_rounded, Colors.greenAccent),
            ],
          ),
          const SizedBox(height: 32),

          // Bouton de sortie
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                widget.onDismiss();
              },
              child: Text(
                "Terminer et quitter",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onPrimary),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildMetric(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
        ),
      ],
    );
  }
}