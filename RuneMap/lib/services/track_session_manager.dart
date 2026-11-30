
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:runemap/features/map/controller/map_game_controller.dart';
import 'package:runemap/main.dart';
import '../models/track.dart';
import 'api_service.dart';
import 'auth_service.dart';

enum SessionState { idle, preview, active, paused, completed }

/// Gestionnaire d'état pour les sessions de parcours actifs (preview, active, paused, completed),
/// le suivi de la distance, des waypoints, du temps écoulé et des gains d'XP.
class TrackSessionManager extends ChangeNotifier {
  SessionState _state = SessionState.idle;
  double _distanceCovered = 0.0;
  double _distanceRemaining = 0.0;
  int _currentWaypointIndex = 0;

  Track? _currentTrack;
  Track? get currentTrack => _currentTrack;

  final Stopwatch _stopwatch = Stopwatch();

  final ApiService _apiService = ApiService();

  final AuthService _authService = AuthService();

  int _runeDotsCollected = 0;
  int get runeDotsCollected => _runeDotsCollected;
  int get totalEarnedXp => (_currentTrack?.rewardXp ?? 0) + (_runeDotsCollected * 4);

  void addCollectedRuneDots(int count) {
    _runeDotsCollected += count;
    notifyListeners();
  }




  List<LatLng> _coordinates = [];
  LatLng? _lastKnownPos;

  SessionState get state => _state;
  Duration get elapsedTime => _stopwatch.elapsed;
  double get distanceCovered => _distanceCovered;
  double get distanceRemaining => _distanceRemaining;
  int get currentWaypointIndex => _currentWaypointIndex;

  double get progressPercentage {
    if (_coordinates.isEmpty) return 0.0;
    final progress = _currentWaypointIndex / _coordinates.length;
    return progress.clamp(0.0, 1.0);
  }

  LatLng? get nextTargetPoint {
    if (_coordinates.isEmpty || _currentWaypointIndex >= _coordinates.length) {
      return null;
    }
    return _coordinates[_currentWaypointIndex];
  }

  void initPreview(Track track) {
    _currentTrack = track;
    _distanceCovered = 0.0;
    _distanceRemaining = track.distanceMeters ?? 0.0;
    _coordinates = track.routeGeometry ?? [];
    _lastKnownPos = null;
    _currentWaypointIndex = 0;
    _runeDotsCollected = 0;
    _stopwatch.reset();
    _state = SessionState.preview;
    notifyListeners();
  }

  Future<bool> startSession(LatLng userPos, {bool bypassStartCheck = false}) async {
    const double startToleranceMeters = 25.0;
    debugPrint("startSession - État actuel: $_state, Nb coordonnées: ${_coordinates.length}");

    if (_state != SessionState.preview || _coordinates.isEmpty) {
      return false;
    }

    if (!bypassStartCheck) {
      final double startPointDistance = Geolocator.distanceBetween(
        userPos.latitude,
        userPos.longitude,
        _coordinates.first.latitude,
        _coordinates.first.longitude,
      );
      debugPrint("Distance au départ : $startPointDistance m (tolérance : $startToleranceMeters m)");

      if (startPointDistance > startToleranceMeters) {
        return false;
      }
    }

    // 1. Démarrage de la session locale (priorité offline-first)
    _stopwatch.start();
    _state = SessionState.active;
    _lastKnownPos = userPos;
    _recalculateDistanceRemaining(userPos);
    notifyListeners();

    // 2. Synchronisation distante asynchrone sécurisée
    if (await _authService.isConnected()) {
      logger.i("Synchronisation en cours...");
      try {
        final rawId = await _authService.getUserId();
        logger.w("Raw id : $rawId");
        if (rawId != null && _currentTrack != null) {
          final userId = int.tryParse(rawId.toString());
          logger.w(userId);
          if (userId != null) {
            // Lancement en arrière-plan sans bloquer la course
            logger.i("Lancement en arrière-plan...");
            unawaited(_apiService.startTrackProgression(_currentTrack!.id, userId));
          }
        }
      } catch (e) {
        debugPrint("Avertissement synchronisation début de course: $e");
      }
    }

    return true;
  }

  bool pauseSession() {
    if (_state == SessionState.active) {
      _stopwatch.stop();
      _state = SessionState.paused;
      notifyListeners();
      return true;
    }
    return false;
  }

  bool resumeSession() {
    if (_state == SessionState.paused) {
      _stopwatch.start();
      _state = SessionState.active;
      notifyListeners();
      return true;
    }
    return false;
  }

  bool cancelSession() {
    if (_state != SessionState.idle) {
      _stopwatch.reset();
      _distanceCovered = 0.0;
      _distanceRemaining = 0.0;
      _currentWaypointIndex = 0;
      _runeDotsCollected = 0;
      _lastKnownPos = null;
      _currentTrack = null;
      _coordinates = [];
      _state = SessionState.idle;
      notifyListeners();
      return true;
    }
    return false;
  }

  void forceCompleteForDebug({int simulatedScore = 50}) {
    _stopwatch.stop();
    _state = SessionState.completed;
    if (_distanceCovered == 0) {
      _distanceCovered = 1450.0; // 1.45 km simulé
    }
    profileManager.addXp(totalEarnedXp);
    notifyListeners();
    _state = SessionState.idle;
  }



  Future<void> updatePosition(LatLng newPos) async {
    if (_state != SessionState.active || _coordinates.isEmpty) return;

    // 1. Distance cumulée
    if (_lastKnownPos != null) {
      final double step = Geolocator.distanceBetween(
        _lastKnownPos!.latitude,
        _lastKnownPos!.longitude,
        newPos.latitude,
        newPos.longitude,
      );
      // On cumule si le déplacement est réel (> 0.05 m pour supporter les sous-pas fluides) et non aberrant (< 50 m/s)
      if (step >= 0.05 && step < 50.0) {
        _distanceCovered += step;
      }
    }
    _lastKnownPos = newPos;

    // 2. Recherche locale du point le plus proche (fenêtrée pour éviter les sauts sur les boucles du tracé)
    const double maxTrackingDistance = 35.0; // Tolérance d'écart au tracé
    int bestIndex = _currentWaypointIndex;
    double minDistance = double.infinity;

    int searchStart = _currentWaypointIndex;
    int searchEnd = math.min(_coordinates.length, _currentWaypointIndex + 30);

    for (int i = searchStart; i < searchEnd; i++) {
      final double dist = Geolocator.distanceBetween(
        _coordinates[i].latitude,
        _coordinates[i].longitude,
        newPos.latitude,
        newPos.longitude,
      );
      if (dist < minDistance) {
        minDistance = dist;
        bestIndex = i;
      }
    }

    // Si on s'est rapproché d'un point plus loin sur la trace dans la fenêtre locale
    if (bestIndex >= _currentWaypointIndex && minDistance <= maxTrackingDistance) {
      _currentWaypointIndex = bestIndex;
    }

    // 3. Arrivée à la fin (avec tolérance si proche de la fin même si des points intermédiaires ont été sautés)
    final double distToEnd = Geolocator.distanceBetween(
      newPos.latitude,
      newPos.longitude,
      _coordinates.last.latitude,
      _coordinates.last.longitude,
    );

    final bool isNearFinish = distToEnd <= 25.0;
    final bool hasAdvancedEnough = _currentWaypointIndex >= _coordinates.length - 5;

    if (isNearFinish && hasAdvancedEnough) {
      _distanceRemaining = 0.0;
      _stopwatch.stop();
      _state = SessionState.completed;

      profileManager.addXp(totalEarnedXp);

      if (await _authService.isConnected()) {
        final rawId = await _authService.getUserId();
        if (rawId != null && _currentTrack != null) {
          final userId = int.tryParse(rawId.toString());
          if (userId != null) {
            final trackId = _currentTrack!.id;
            _apiService.markTrackAsCompleted(userId, trackId);
          }
        }
      }
      notifyListeners();
      return;
    }

    _recalculateDistanceRemaining(newPos);
    notifyListeners();
  }

  void _recalculateDistanceRemaining(LatLng userPos) {
    if (_currentWaypointIndex >= _coordinates.length) {
      _distanceRemaining = 0.0;
      return;
    }

    // Distance jusqu'au point cible courant
    final LatLng nextPoint = _coordinates[_currentWaypointIndex];
    double remaining = Geolocator.distanceBetween(
      userPos.latitude,
      userPos.longitude,
      nextPoint.latitude,
      nextPoint.longitude,
    );

    // Somme des segments restants jusqu'au bout du tracé
    for (int i = _currentWaypointIndex; i < _coordinates.length - 1; i++) {
      remaining += Geolocator.distanceBetween(
        _coordinates[i].latitude,
        _coordinates[i].longitude,
        _coordinates[i + 1].latitude,
        _coordinates[i + 1].longitude,
      );
    }

    _distanceRemaining = remaining;
  }


}
