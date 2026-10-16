import 'package:flutter/material.dart';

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
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E2C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            "Parcours Terminé !",
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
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
                backgroundColor: Colors.blueAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                widget.onDismiss();
              },
              child: const Text(
                "Terminer et quitter",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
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
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ),
      ],
    );
  }
}