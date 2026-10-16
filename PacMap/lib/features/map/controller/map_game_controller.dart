import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../services/track_session_manager.dart';
import '../../../utils/geo_utils.dart';
import '../services/map_layer_manager.dart';
import 'package:logger/logger.dart';

final logger = Logger(
  printer: PrettyPrinter(
    methodCount: 0,
    colors: true,
    printEmojis: false,
  ),
);


class MapGameController extends ChangeNotifier {
  final MapLibreMapController mapController;
  final MapLayerManager layerManager;
  final dynamic sessionManager;

  // Animation orbitale
  AnimationController? _orbitController;
  Animation<double>? _orbitAnimation;
  LatLng? _orbitCenter;
  double _orbitZoom = 15.5;

  bool isCameraAnimating = false;
  List<ll.LatLng> activePacDots = [];
  dynamic currentTrack;

  MyLocationTrackingMode _currentTrackingMode = MyLocationTrackingMode.trackingCompass;

  double _filteredSpeed = 0.0;

  MapGameController({
    required this.mapController,
    required this.layerManager,
    required this.sessionManager,
  });

  //
  void updateAutoTrackingMode(Position position) {
    if (sessionManager.state != SessionState.active) return;

    // Vitesse rapportée par le GPS (>= 0)
    final double rawSpeed = position.speed >= 0 ? position.speed : 0.0;

    // Filtre passe-bas basique pour absorber les sauts de mesure
    _filteredSpeed = (_filteredSpeed * 0.7) + (rawSpeed * 0.3);

    // Seuils avec hystérésis (en m/s) : 1.4 m/s ≈ 5 km/h, 1.0 m/s ≈ 3.6 km/h
    const double speedToGpsThreshold = 1.4;
    const double speedToCompassThreshold = 1.0;

    MyLocationTrackingMode targetMode = _currentTrackingMode;

    if (_currentTrackingMode == MyLocationTrackingMode.trackingCompass &&
        _filteredSpeed > speedToGpsThreshold) {
      targetMode = MyLocationTrackingMode.trackingGps;
    } else if (_currentTrackingMode == MyLocationTrackingMode.trackingGps &&
        _filteredSpeed < speedToCompassThreshold) {
      targetMode = MyLocationTrackingMode.trackingCompass;
    }

    if (targetMode != _currentTrackingMode) {
      _currentTrackingMode = targetMode;
      _applyTrackingMode(_currentTrackingMode);
    }
  }
  Future<void> _applyTrackingMode(MyLocationTrackingMode mode) async {
    try {
      await mapController.updateMyLocationTrackingMode(mode);
      await mapController.setTrackingCameraOptions(
        tilt: 55.0,
        duration: const Duration(milliseconds: 300),
      );
      debugPrint("Bascule caméra auto vers : $mode");
    } catch (e) {
      debugPrint("Erreur lors de la bascule du mode de suivi : $e");
    }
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
      await _evaluatePosition(lastKnownPos);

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
    required double tilt,
    double? zoom,
  }) async {
    try {
      if (zoom != null) {
        await mapController.animateCamera(
          CameraUpdate.zoomTo(zoom),
          duration: const Duration(milliseconds: 200),
        );
      }

      await mapController.updateMyLocationTrackingMode(
        MyLocationTrackingMode.trackingCompass,
      );

      final double clampedTilt = tilt.clamp(0.0, 60.0);

      // duration: Duration.zero ou null évite de créer un ValueAnimator Android
      // qui risque d'être annulé deux fois en cas de touch immédiat
      await mapController.setTrackingCameraOptions(
        tilt: clampedTilt,
        duration: Duration.zero,
      );
    } catch (e) {
      debugPrint("Erreur ignorée sur setTrackingCameraOptions : $e");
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
      await _evaluatePosition(lastKnownPos);
    } else {
      // Cas arrêt / désélection
      sessionManager.cancelSession();
      activePacDots.clear();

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

  Future<void> _evaluatePosition(LatLng? fallbackPos) async {
    ll.LatLng? userPos;

    if (fallbackPos != null) {
      userPos = ll.LatLng(fallbackPos.latitude, fallbackPos.longitude);
    } else {
      final pos = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition();
      userPos = ll.LatLng(pos.latitude, pos.longitude);
    }

    if (userPos != null) {
      checkApproach(userPos);
    }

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

    activePacDots = GeoUtils.generatePacDots(dotPoints, spacingMeters: 50.0);
    await layerManager.displayPacDots(activePacDots);
  }



  Future<void> _displayTrack(dynamic track) async {
    final routeGeometry = track.routeGeometry;
    if (routeGeometry == null || routeGeometry.isEmpty) return;

    final geometry = routeGeometry
        .map<LatLng>((pt) => LatLng(pt.latitude, pt.longitude))
        .toList();

    // Affichage tracé, départ, arrivée
    await layerManager.displayTrackRoute(geometry);

    // Génération et affichage des pac-gommes
    final dotPoints = routeGeometry
        .map<ll.LatLng>((pt) => ll.LatLng(pt.latitude, pt.longitude))
        .toList();

    activePacDots = GeoUtils.generatePacDots(dotPoints, spacingMeters: 25.0);
    await layerManager.displayPacDots(activePacDots);

    // Calcul du centre et cadrage orbital
    final bounds = GeoUtils.calculateBounds(geometry);
    final center = LatLng(
      (bounds.southwest.latitude + bounds.northeast.latitude) / 2,
      (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
    );

    try {
      await startOrbitAnimation(geometry.first, center, 15.5);
    } catch (e) {
      debugPrint("Arrêt animation orbitale : $e");
    }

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
    );
  }

  // ---------------------------------------------------------------------------
  // 3. APPROCHE & DÉTECTION DU DÉPART
  // ---------------------------------------------------------------------------

  void checkApproach(ll.LatLng userPos) {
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
      final started = sessionManager.startSession(userPos);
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

  bool checkPacDotPickup(Position userPos, {double pickupRadiusMeters = 20.0}) {
    logger.i("Check gommes : ${activePacDots.length} restantes | User: ${userPos.latitude}, ${userPos.longitude}");
    if (activePacDots.isEmpty) return false;

    final initialCount = activePacDots.length;

    activePacDots.removeWhere((dot) {
      final distance = Geolocator.distanceBetween(
        userPos.latitude,
        userPos.longitude,
        dot.latitude,
        dot.longitude,
      );
      return distance <= pickupRadiusMeters;
    });

    if (activePacDots.length < initialCount) {
      layerManager.updatePacDots(activePacDots);
      notifyListeners();
      return true;
    }

    return false;
  }

  @override
  void dispose() {
    _orbitController?.dispose();
    super.dispose();
  }
}