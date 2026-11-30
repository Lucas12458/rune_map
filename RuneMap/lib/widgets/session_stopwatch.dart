import 'dart:async';
import 'package:flutter/widgets.dart';
import '../services/track_session_manager.dart';

/// Widget chronomètre affichant en temps réel la durée d'une session de parcours active.
class SessionStopwatch extends StatefulWidget{
  final TrackSessionManager sessionManager;

  const SessionStopwatch({
    super.key,
    required this.sessionManager,
  });

  @override
  State<SessionStopwatch> createState() => _SessionStopwatchState() ;

}

class _SessionStopwatchState extends State<SessionStopwatch>{

  Timer? _timer;

  void startTimer() {
    // 1. Sécurité : coupe un éventuel timer existant
    _timer?.cancel();

    // 2. Lance la répétition chaque seconde
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  void stopTimer(){
    _timer?.cancel();

    if (mounted) {
      setState(() {});
    }
  }


  @override
  void initState() {
    super.initState();
    widget.sessionManager.addListener(_onSessionStateChanged);
    if (widget.sessionManager.state == SessionState.active) {
      startTimer();
    }
  }

  void _onSessionStateChanged() {
    if (widget.sessionManager.state == SessionState.active) {
      startTimer();
    } else {
      stopTimer();
    }
  }

  @override
  void dispose() {
    widget.sessionManager.removeListener(_onSessionStateChanged);
    _timer?.cancel();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final Duration time = widget.sessionManager.elapsedTime;
    return Text(
      _formatDuration(time),
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
    );
  }


  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');

    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}