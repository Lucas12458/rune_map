import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:runemap/features/achievement/controller/achievement_manager.dart';
import 'package:runemap/models/achievement.dart';
import 'package:runemap/services/profile_manager.dart';
import 'package:vibration/vibration.dart';

import '../../../services/track_session_manager.dart';
import '../../../utils/geo_utils.dart';
import '../services/map_layer_manager.dart';
import '../../../models/enemy.dart';
import 'package:logger/logger.dart';

final logger = Logger(
  printer: PrettyPrinter(
    methodCount: 0,
    colors: true,
    printEmojis: false,
  ),
);


/// Contrôleur principal de la logique de jeu sur la carte.
/// Gère l'apparition et le suivi des ennemis, la collecte des pac-gommes,
/// l'animation de la caméra et l'évaluation des rencontres en jeu.
class MapGameController extends ChangeNotifier {
  final MapLibreMapController mapController;
  final MapLayerManager layerManager;
  final dynamic sessionManager;

  final AchievementManager achievementManager;
  final ProfileManager profileManager;

  // Animation orbitale
  AnimationController? _orbitController;
  Animation<double>? _orbitAnimation;
  LatLng? _orbitCenter;
  double _orbitZoom = 15.5;

  bool isCameraAnimating = false;
  List<ll.LatLng> activeRuneDots = [];
  List<Enemy> activeEnemies = [];
  dynamic currentTrack;

  ll.LatLng? _lastPlayerPos;
  ll.LatLng? _lastSpawnCenter;

  void initEnemies(ll.LatLng center) {
    _lastSpawnCenter = center;
    _lastPlayerPos = center;
    activeEnemies = GeoUtils.generateEnemies(center, maxRadiusMeters: 200.0);
    layerManager.displayEnemies(activeEnemies);
    notifyListeners();
  }

  void updateEnemiesAroundPlayer(ll.LatLng playerPos, {int targetCount = 15, double maxRadiusMeters = 200.0}) {
    _lastPlayerPos = playerPos;

    if (activeEnemies.isEmpty) {
      initEnemies(playerPos);
      return;
    }

    if (_lastSpawnCenter != null) {
      final moveDistance = Geolocator.distanceBetween(
        _lastSpawnCenter!.latitude,
        _lastSpawnCenter!.longitude,
        playerPos.latitude,
        playerPos.longitude,
      );
      if (moveDistance > 50.0) {
        _lastSpawnCenter = playerPos;
        activeEnemies.removeWhere((enemy) {
          final distance = Geolocator.distanceBetween(
            playerPos.latitude,
            playerPos.longitude,
            enemy.position.latitude,
            enemy.position.longitude,
          );
          return distance > maxRadiusMeters;
        });
      }
    }

    final initialCount = activeEnemies.length;

    // 1. Supprimer les ennemis trop éloignés (> maxRadiusMeters)
    activeEnemies.removeWhere((enemy) {
      final distance = Geolocator.distanceBetween(
        playerPos.latitude,
        playerPos.longitude,
        enemy.position.latitude,
        enemy.position.longitude,
      );
      return distance > maxRadiusMeters;
    });

    // 2. Faire apparaître de nouveaux ennemis si le nombre descend en dessous de targetCount
    if (activeEnemies.length < targetCount) {
      final int needed = targetCount - activeEnemies.length;
      final random = math.Random();
      const distance = ll.Distance();

      for (int i = 0; i < needed; i++) {
        final double radius = 20.0 + random.nextDouble() * (maxRadiusMeters - 20.0);
        final double bearing = random.nextDouble() * 360.0;
        final ll.LatLng pos = distance.offset(playerPos, radius, bearing);
        final EnemyType type = EnemyType.values[random.nextInt(EnemyType.values.length)];

        activeEnemies.add(Enemy(
          id: 'enemy_dyn_${DateTime.now().millisecondsSinceEpoch}_$i',
          type: type,
          position: pos,
        ));
      }
    }

    if (activeEnemies.length != initialCount) {
      layerManager.updateEnemies(activeEnemies);
      notifyListeners();
    }
  }

  Enemy? checkEnemyEncounter(Position userPos, {double encounterRadiusMeters = 15.0}) {
    if (activeEnemies.isEmpty) return null;

    for (final enemy in activeEnemies) {
      final distance = Geolocator.distanceBetween(
        userPos.latitude,
        userPos.longitude,
        enemy.position.latitude,
        enemy.position.longitude,
      );

      if (distance <= (enemy.detectionRadius > 0 ? enemy.detectionRadius : encounterRadiusMeters)) {
        activeEnemies.remove(enemy);
        layerManager.updateEnemies(activeEnemies);
        notifyListeners();
        _scheduleDelayedRespawn();
        return enemy;
      }
    }
    return null;
  }

  void removeEnemy(Enemy enemy) {
    activeEnemies.remove(enemy);
    layerManager.updateEnemies(activeEnemies);
    notifyListeners();
    _scheduleDelayedRespawn();
  }

  void _scheduleDelayedRespawn() {
    Future.delayed(const Duration(seconds: 35), () {
      if (_lastPlayerPos != null) {
        spawnEnemyNear(_lastPlayerPos!);
      }
    });
  }

  Enemy spawnEnemyNear(ll.LatLng playerPos) {
    final random = math.Random();
    const distance = ll.Distance();
    final double radius = 20.0 + random.nextDouble() * 100.0; // 20 à 120 mètres
    final double bearing = random.nextDouble() * 360.0;
    final pos = distance.offset(playerPos, radius, bearing);
    final type = EnemyType.values[random.nextInt(EnemyType.values.length)];

    final enemy = Enemy(
      id: 'enemy_respawn_${DateTime.now().millisecondsSinceEpoch}',
      type: type,
      position: pos,
    );

    activeEnemies.add(enemy);
    layerManager.updateEnemies(activeEnemies);
    notifyListeners();
    return enemy;
  }

  double _filteredSpeed = 0.0;

  // Tolérance pour valider l'arrivée en mètres
  static const double finishToleranceMeters = 25.0;

  MapGameController({
    required this.mapController,
    required this.layerManager,
    required this.sessionManager,
    required this.achievementManager,
    required this.profileManager,
  });

  void updateAutoTrackingMode(Position position, [LatLng? playerPos]) {
    final pos = playerPos ?? LatLng(position.latitude, position.longitude);
    _lastPlayerPos = ll.LatLng(pos.latitude, pos.longitude);
    if (sessionManager.state != SessionState.active) return;

    // Vitesse rapportée par le GPS (>= 0)
    final double rawSpeed = position.speed >= 0 ? position.speed : 0.0;

    // Filtre passe-bas basique pour absorber les sauts de mesure
    _filteredSpeed = (_filteredSpeed * 0.7) + (rawSpeed * 0.3);

    mapController.moveCamera(
      CameraUpdate.newLatLng(pos),
    );
  }


  // ---------------------------------------------------------------------------
  // 1. GESTION DE L'ANIMATION ORBITALE (vsync injecté depuis le State)
  // ---------------------------------------------------------------------------

  void initOrbitController(TickerProvider vsync) {
    _orbitController = AnimationController(
      vsync: vsync,
      duration: const Duration(seconds: 12),
    )..addListener(_onOrbitTick);
  }

  void _onOrbitTick() {
    if (_orbitCenter == null || _orbitAnimation == null) return;

    mapController.moveCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: _orbitCenter!,
          zoom: _orbitZoom,
          tilt: 50.0,
          bearing: _orbitAnimation!.value % 360.0,
        ),
      ),
    );
  }

  Future<void> startOrbitAnimation(
      LatLng startPoint,
      LatLng centerPoint,
      double zoomLevel,
      ) async {
    if (_orbitController == null) return;

    _orbitCenter = centerPoint;
    _orbitZoom = zoomLevel;

    _orbitController!.stop();
    _orbitController!.reset();

    final double startBearing = GeoUtils.calculateBearing(
      startPoint,
      centerPoint,
    );

    _orbitAnimation = Tween<double>(
      begin: startBearing,
      end: startBearing + 360.0,
    ).animate(
      CurvedAnimation(
        parent: _orbitController!,
        curve: Curves.linear,
      ),
    );

    await _orbitController!.forward();
  }

  Future<void> stopOrbitAnimation(LatLng? lastKnownPos) async {
    if (isCameraAnimating || (_orbitController?.isAnimating ?? false)) {
      _orbitController?.stop();
      _orbitCenter = null;
      isCameraAnimating = false;
      notifyListeners();

      // 1. Évaluer la position en premier pour savoir si la session démarre
      await evaluatePosition(lastKnownPos);

      // 2. Choisir la bonne caméra selon l'état résultant
      if (sessionManager.state == SessionState.active) {
        // Le joueur est sur place (<= 25m) : SUIVI DU JOUEUR EN 3D
        await enableTrackingCamera(tilt: 55.0, zoom: 18.0);
      } else if (currentTrack != null) {
        // Le joueur est encore loin : CADRAGE DU DÉPART DU PARCOURS
        final routeGeometry = currentTrack.routeGeometry;
        if (routeGeometry != null && routeGeometry.isNotEmpty) {
          final geometry = routeGeometry
              .map<LatLng>((pt) => LatLng(pt.latitude, pt.longitude))
              .toList();

          final double initialBearing = geometry.length >= 2
              ? GeoUtils.calculateBearing(geometry[0], geometry[1])
              : 0.0;

          try {
            await mapController.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(
                  target: geometry.first,
                  zoom: 18.0,
                  tilt: 55.0,
                  bearing: initialBearing,
                ),
              ),
              duration: const Duration(milliseconds: 600),
            );
          } catch (e) {
            debugPrint("Erreur lors du recentrage sur le départ : $e");
          }
        }
      }
    }
  }

  // Gère la cinématique de caméra
  Future<void> _runOrbitCinematic(dynamic track) async {
    final routeGeometry = track.routeGeometry;
    if (routeGeometry == null || routeGeometry.isEmpty) return;

    final geometry = routeGeometry
        .map<LatLng>((pt) => LatLng(pt.latitude, pt.longitude))
        .toList();

    final bounds = GeoUtils.calculateBounds(geometry);
    final center = LatLng(
      (bounds.southwest.latitude + bounds.northeast.latitude) / 2,
      (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
    );

    // Lance la cinématique
    await startOrbitAnimation(geometry.first, center, 15.5);

    // Si l'utilisateur a interrompu manuellement l'animation avec son doigt,
    // isCameraAnimating est déjà passé à false : on évite un second appel redondant.
    if (!isCameraAnimating && sessionManager.state == SessionState.active) {
      return;
    }

    // Fin normale de l'animation (non coupée) : cadrage final sur le départ
    final double initialBearing = geometry.length >= 2
        ? GeoUtils.calculateBearing(geometry[0], geometry[1])
        : 0.0;

    await mapController.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: geometry.first,
          zoom: 18.0,
          tilt: 55.0,
          bearing: initialBearing,
        ),
      ),
      duration: const Duration(milliseconds: 600),
    );
  }


  Future<void> enableTrackingCamera({
    LatLng? position,
    required double tilt,
    double? zoom,
  }) async {
    try {
      final targetPos = position ?? (_lastPlayerPos != null ? LatLng(_lastPlayerPos!.latitude, _lastPlayerPos!.longitude) : null);
      if (targetPos == null) return;

      final double clampedTilt = tilt.clamp(0.0, 60.0);
      await mapController.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: targetPos,
            zoom: zoom ?? 18.0,
            tilt: clampedTilt,
          ),
        ),
        duration: const Duration(milliseconds: 300),
      );
    } catch (e) {
      debugPrint("Erreur recentrage caméra : $e");
    }
  }

  // ---------------------------------------------------------------------------
  // 2. FLUX DU PARCOURS (LANCEMENT & ARRÊT)
  // ---------------------------------------------------------------------------

  Future<void> handleTrackChanged(
      dynamic newTrack,
      LatLng? lastKnownPos,
      ) async {
    currentTrack = newTrack;

    // 1. Nettoyage
    isCameraAnimating = false;
    _orbitController?.stop();
    await mapController.clearLines();
    await layerManager.clearTrackRoute();
    notifyListeners();

    if (newTrack != null) {
      sessionManager.initPreview(newTrack);

      // 2. Affichage des tracés et des pac-gommes
      await _displayTrackGraphics(newTrack);

      // 3. Lancer impérativement l'animation orbitale
      isCameraAnimating = true;
      notifyListeners();

      try {
        await _runOrbitCinematic(newTrack);
      } catch (_) {
        // Interrompu par un tap utilisateur
      }

      isCameraAnimating = false;
      notifyListeners();

      // 4. Évaluation de l'approche à l'issue de l'animation
      await evaluatePosition(lastKnownPos);
    } else {
      // Cas arrêt / désélection
      sessionManager.cancelSession();
      activeRuneDots.clear();

      if (lastKnownPos != null) {
        await mapController.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: lastKnownPos,
              zoom: 16.0,
              tilt: 45.0,
              bearing: 0.0,
            ),
          ),
        );
      }
      notifyListeners();
    }
  }

  Future<void> evaluatePosition(LatLng? fallbackPos) async {
    ll.LatLng? userPos;

    if (fallbackPos != null) {
      userPos = ll.LatLng(fallbackPos.latitude, fallbackPos.longitude);
    } else {
      try {
        final pos = await Geolocator.getLastKnownPosition() ??
            await Geolocator.getCurrentPosition();
        userPos = ll.LatLng(pos.latitude, pos.longitude);
      } catch (e) {
        logger.w("Avertissement: Impossible d'obtenir la position GPS dans evaluatePosition : $e");
        return;
      }
    }

    checkApproach(userPos);

    // Si le joueur est à <= 25 m, checkApproach l'a basculé en SessionState.active
    if (sessionManager.state == SessionState.active) {
      await enableTrackingCamera(tilt: 45.0);
    }
  }

  // Affiche les lignes et les symboles uniquement (très rapide)
  Future<void> _displayTrackGraphics(dynamic track) async {
    final routeGeometry = track.routeGeometry;
    if (routeGeometry == null || routeGeometry.isEmpty) return;

    final geometry = routeGeometry
        .map<LatLng>((pt) => LatLng(pt.latitude, pt.longitude))
        .toList();

    await layerManager.displayTrackRoute(geometry);

    final dotPoints = routeGeometry
        .map<ll.LatLng>((pt) => ll.LatLng(pt.latitude, pt.longitude))
        .toList();

    activeRuneDots = GeoUtils.generateRuneDots(dotPoints, spacingMeters: 50.0);
    await layerManager.displayRuneDots(activeRuneDots);
  }

  Future<List<Achievement>> handleTrackCompletion() async {
    final distance = sessionManager.distanceCovered;
    final pellets = sessionManager.runeDotsCollected;

    List<Achievement> achievements = await achievementManager.evaluateCompletedTrack(
      sessionDistanceMeters: distance,
      sessionPelletsEaten: pellets,
      profileManager: profileManager,
    );

    return achievements;
  }





  // ---------------------------------------------------------------------------
  // 3. APPROCHE & DÉTECTION DU DÉPART
  // ---------------------------------------------------------------------------

  void checkApproach(ll.LatLng userPos) async{
    if (sessionManager.state != SessionState.preview || currentTrack == null) {
      layerManager.clearApproachLine();
      return;
    }

    final coordinates = currentTrack.routeGeometry;
    if (coordinates == null || coordinates.isEmpty) {
      layerManager.clearApproachLine();
      return;
    }

    final startPos = coordinates.first;
    final startLatLng = ll.LatLng(startPos.latitude, startPos.longitude);

    final double distance = Geolocator.distanceBetween(
      userPos.latitude,
      userPos.longitude,
      startPos.latitude,
      startPos.longitude,
    );

    if (distance <= 25.0) {
      layerManager.clearApproachLine();
      final started = await sessionManager.startSession(userPos);
      if (started) {
        notifyListeners();
      }
    } else if (distance <= 100.0) {
      layerManager.updateApproachLine(userPos, startLatLng);
    } else {
      layerManager.clearApproachLine();
    }
  }

  // ---------------------------------------------------------------------------
  // 4. COLLECTE DES PAC-GOMMES PENDANT LE PARCOURS
  // ---------------------------------------------------------------------------

  bool checkRuneDotPickup(Position userPos, {double pickupRadiusMeters = 20.0}) {
    //logger.i("Check gommes : ${activeRuneDots.length} restantes | User: ${userPos.latitude}, ${userPos.longitude}");
    if (activeRuneDots.isEmpty) return false;

    final initialCount = activeRuneDots.length;

    activeRuneDots.removeWhere((dot) {
      final distance = Geolocator.distanceBetween(
        userPos.latitude,
        userPos.longitude,
        dot.latitude,
        dot.longitude,
      );
      return distance <= pickupRadiusMeters;
    });

    if (activeRuneDots.length < initialCount) {
      final collectedCount = initialCount - activeRuneDots.length;
      try {
        sessionManager.addCollectedRuneDots(collectedCount);
      } catch (_) {}

      layerManager.updateRuneDots(activeRuneDots);
      notifyListeners();
      return true;
    }

    return false;
  }

  Timer? _mockWalkingTimer;

  Future<void> forceMockWalkingForDebug({Duration subStepInterval = const Duration(milliseconds: 50)}) async {
    if (currentTrack == null) {
      debugPrint("forceMockWalkingForDebug: Aucun tracé sélectionné.");
      return;
    }

    final routeGeometry = currentTrack.routeGeometry;
    if (routeGeometry == null || routeGeometry.isEmpty) {
      debugPrint("forceMockWalkingForDebug: Géométrie du tracé vide.");
      return;
    }

    _mockWalkingTimer?.cancel();

    if (sessionManager.state == SessionState.preview) {
      final firstPt = routeGeometry.first;
      await sessionManager.startSession(ll.LatLng(firstPt.latitude, firstPt.longitude), bypassStartCheck: true);
    } else if (sessionManager.state == SessionState.idle) {
      sessionManager.initPreview(currentTrack);
      final firstPt = routeGeometry.first;
      await sessionManager.startSession(ll.LatLng(firstPt.latitude, firstPt.longitude), bypassStartCheck: true);
    }

    if (sessionManager.state != SessionState.active) {
      debugPrint("forceMockWalkingForDebug: Impossible de démarrer la session.");
      return;
    }

    int currentIndex = sessionManager.currentWaypointIndex;
    if (currentIndex >= routeGeometry.length - 1) {
      currentIndex = 0;
    }

    double distanceIntoSegment = 0.0;
    const double walkingSpeed = 5; // meters per second

    _mockWalkingTimer = Timer.periodic(subStepInterval, (timer) async {
      if (sessionManager.state != SessionState.active || currentIndex >= routeGeometry.length - 1) {
        timer.cancel();
        return;
      }

      final dt = subStepInterval.inMilliseconds / 1000.0;
      double distanceToMove = walkingSpeed * dt;

      while (distanceToMove > 0 && currentIndex < routeGeometry.length - 1) {
        final startPt = routeGeometry[currentIndex];
        final endPt = routeGeometry[currentIndex + 1];

        final segLen = Geolocator.distanceBetween(
          startPt.latitude,
          startPt.longitude,
          endPt.latitude,
          endPt.longitude,
        );

        if (segLen < 0.01) {
          currentIndex++;
          distanceIntoSegment = 0.0;
          continue;
        }

        final remainingInSeg = segLen - distanceIntoSegment;

        if (distanceToMove >= remainingInSeg) {
          distanceToMove -= remainingInSeg;
          currentIndex++;
          distanceIntoSegment = 0.0;
        } else {
          distanceIntoSegment += distanceToMove;
          distanceToMove = 0.0;
        }
      }

      if (currentIndex >= routeGeometry.length - 1) {
        timer.cancel();
        return;
      }

      final startPt = routeGeometry[currentIndex];
      final endPt = routeGeometry[currentIndex + 1];

      final segLen = Geolocator.distanceBetween(
        startPt.latitude,
        startPt.longitude,
        endPt.latitude,
        endPt.longitude,
      );

      final t = (segLen > 0) ? (distanceIntoSegment / segLen).clamp(0.0, 1.0) : 1.0;

      final lat = startPt.latitude + (endPt.latitude - startPt.latitude) * t;
      final lng = startPt.longitude + (endPt.longitude - startPt.longitude) * t;

      final latLng = ll.LatLng(lat, lng);
      final currentPos = LatLng(lat, lng);
      final startLatLng = LatLng(startPt.latitude, startPt.longitude);
      final endLatLng = LatLng(endPt.latitude, endPt.longitude);

      final bearing = GeoUtils.calculateBearing(startLatLng, endLatLng);

      await layerManager.updatePlayerLocation(currentPos, bearing);
      updateEnemiesAroundPlayer(ll.LatLng(lat, lng));

      final position = Position(
        latitude: lat,
        longitude: lng,
        timestamp: DateTime.now(),
        accuracy: 5.0,
        altitude: 0.0,
        altitudeAccuracy: 1.0,
        heading: bearing,
        headingAccuracy: 1.0,
        speed: walkingSpeed,
        speedAccuracy: 1.0,
      );

      final picked = checkRuneDotPickup(position);
      if (picked) {
        logger.i("Rune-dot picked (mock distance): true");
        if (await Vibration.hasVibrator() == true) {
          Vibration.vibrate(duration: 50);
        }
      }

      await sessionManager.updatePosition(latLng);
      updateAutoTrackingMode(position);

      if (sessionManager.state == SessionState.completed) {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _mockWalkingTimer?.cancel();
    _orbitController?.dispose();
    super.dispose();
  }
}
