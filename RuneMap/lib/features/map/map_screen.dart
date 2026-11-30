import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:logger/logger.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:runemap/features/achievement/controller/achievement_manager.dart';
import 'package:runemap/features/battle/battle_screen.dart';
import 'package:runemap/features/map/services/map_layer_manager.dart';
import 'package:runemap/models/achievement.dart';
import 'package:runemap/models/enemy.dart';
import 'package:runemap/services/profile_manager.dart';
import 'package:vibration/vibration.dart';

import '../../../../models/point_of_interest.dart';
import '../../../../models/track.dart';
import '../../../../services/api_service.dart';
import '../../../../services/connectivity_service.dart';
import '../../../../services/location_status_service.dart';
import '../../../../services/map_offline_service.dart';


import '../../services/track_session_manager.dart';
import '../../theme/runemap_theme.dart';
import '../../theme/theme_controller.dart';
import '../../utils/geo_utils.dart';
import '../../utils/image_converter.dart';
import '../../widgets/end_sheet.dart';
import '../../widgets/session_stopwatch.dart';
import '../user/user_screen.dart';
import 'controller/map_game_controller.dart';

final logger = Logger(
  printer: PrettyPrinter(
    methodCount: 0,
    colors: true,
    printEmojis: false,
  ),
);

/// Écran principal de la carte interactive (MapLibre).
/// Gère le suivi GPS, l'affichage des tracés, des ennemis, des pac-gommes,
/// ainsi que les interactions de jeu en temps réel.
class MapScreen extends StatefulWidget {
  /// Tracé actif sélectionné pour la session en cours
  final Track? activeTrack;
  /// Indique si l'écran de la carte est actif au premier plan
  final bool isActive;
  /// Gestionnaire de session de parcours
  final TrackSessionManager sessionManager;
  /// Callback appelé lorsque le tracé est effacé
  final VoidCallback? onTrackCleared;
  /// Gestionnaire de profil joueur (XP, niveaux, statistiques)
  final ProfileManager profileManager;

  const MapScreen({
    super.key,
    this.activeTrack,
    this.isActive = true,
    required this.sessionManager,
    this.onTrackCleared,
    required this.profileManager,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

/// État associé à [MapScreen] gérant les abonnements GPS, le cycle de vie,
/// la simulation de position en mode debug et le rendu de la carte.
class _MapScreenState extends State<MapScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final ApiService _apiService = ApiService();
  final MapOfflineService _mapOfflineService = MapOfflineService();
  final ConnectivityService _connectivityService = ConnectivityService();
  final LocationStatusService _locationStatusService = LocationStatusService();

  MapLibreMapController? _mapController;
  MapLayerManager? _layerManager;
  MapGameController? _gameController;

  StreamSubscription<Position>? _positionStreamSubscription;
  List<PointOfInterest> _pois = [];
  bool _isLoading = true;
  bool _isInBackground = false;
  bool _isSimulatingLocation = false;
  bool _showDebugButtons = false;
  LatLng? _lastKnownPos;
  double _lastValidBearing = 0.0;

  final AchievementManager _achievementManager = AchievementManager();

  TrackSessionManager get _sessionManager => widget.sessionManager;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _achievementManager.loadAchievements();

    _connectivityService.init();
    _connectivityService.addListener(_onConnectivityChanged);

    _locationStatusService.init();
    _locationStatusService.addListener(_onLocationStatusChanged);

    _sessionManager.addListener(_onSessionStateChanged);

    _gameController?.addListener(_onGameControllerChanged);

    _checkPermissionsAndLoad();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionStreamSubscription?.cancel();
    _gameController?.removeListener(_onGameControllerChanged);
    _gameController?.dispose();
    _connectivityService.removeListener(_onConnectivityChanged);
    _connectivityService.dispose();
    _locationStatusService.removeListener(_onLocationStatusChanged);
    super.dispose();
  }

  void _onGameControllerChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onConnectivityChanged() {
    if (!mounted) return;
    setState(() {});
    if (!_isLoading && _connectivityService.isConnected && _pois.isEmpty) {
      _checkPermissionsAndLoad();
    }
  }

  void _onLocationStatusChanged() async {
    if (!mounted) return;
    setState(() {});

    if (!_locationStatusService.isGpsEnabled) {
      // Si l'utilisateur désactive la localisation, on coupe le flux GPS pour éviter les popups en boucle
      await _positionStreamSubscription?.cancel();
      _positionStreamSubscription = null;
    } else {
      // Si la localisation est réactivée et qu'on n'a pas de stream actif
      if (_positionStreamSubscription == null && !_isLoading) {
        await _checkPermissionsAndLoad();
        if (!mounted) return;
        _resetCamera();
      }
    }
  }

  void _onSessionStateChanged() {
    if (!mounted) return;
    setState(() {});

    switch (_sessionManager.state) {
      case SessionState.active:
        _gameController?.enableTrackingCamera(tilt: 45.0);
        break;
      case SessionState.idle:
        _layerManager?.clearTrackRoute();
        _mapController?.updateMyLocationTrackingMode(MyLocationTrackingMode.none);
        break;
      case SessionState.completed:
        _mapController?.updateMyLocationTrackingMode(MyLocationTrackingMode.none);
        _gameController?.handleTrackCompletion().then((newlyUnlocked) {
          if (!mounted) return;
          for (final Achievement badge in newlyUnlocked) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: Theme.of(context).colorScheme.surface,
                content: Row(
                  children: [
                    Icon(badge.icon, color: Theme.of(context).colorScheme.secondary),
                    const SizedBox(width: 12),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("SUCCÈS DÉBLOQUÉ !", style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.bold, fontSize: 11)),
                        Text(badge.title, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
                duration: const Duration(seconds: 4),
              ),
            );
          }
        });

        EndSheet.show(
          context,
          score: _sessionManager.totalEarnedXp,
          duration: _sessionManager.elapsedTime,
          distanceMeters: _sessionManager.distanceCovered,
          onDismiss: () {
            widget.onTrackCleared?.call();
          },
        );
        break;
      default:
        break;
    }
  }

  Future<void> _resetCamera() async {
    if (_lastKnownPos == null || _mapController == null) return;

    _gameController?.stopOrbitAnimation(_lastKnownPos);

    final bool isSessionActive = _sessionManager.state == SessionState.active;

    if (isSessionActive) {
      // Session en cours : zoom dynamique 18.0 et tilt prononcé (55°)
      await _gameController?.enableTrackingCamera(
        position: _lastKnownPos,
        tilt: 55.0,
        zoom: 18.0,
      );
    } else {
      // Repérage libre : zoom 16.0 et inclinaison modérée (45°)
      await _gameController?.enableTrackingCamera(
        position: _lastKnownPos,
        tilt: 45.0,
        zoom: 16.0,
      );
    }
  }

  void _centerMapOnInitialPosition() {
    if (_mapController == null || _lastKnownPos == null) return;

    _mapController!.moveCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: _lastKnownPos!,
          zoom: 17.0,
          tilt: 45.0,
        ),
      ),
    );
  }

  // Méthode de simulation de position aux coordonnées par défaut (Mode Debug) - Toggle
  void _toggleDefaultLocationSimulationForDebug() {
    if (!kDebugMode) return;

    setState(() {
      _isSimulatingLocation = !_isSimulatingLocation;
    });

    const defaultLat = 45.64148679622499;
    const defaultLng = 5.869385986376887;
    final defLatLng = LatLng(defaultLat, defaultLng);
    final defLlLatLng = ll.LatLng(defaultLat, defaultLng);

    if (_isSimulatingLocation) {
      _positionStreamSubscription?.cancel();
      _positionStreamSubscription = null;

      setState(() {
        _lastKnownPos = defLatLng;
      });

      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: defLatLng,
            zoom: 16.0,
            tilt: 60.0,
            bearing: 0.0,
          ),
        ),
      );

      _layerManager?.updatePlayerLocation(defLatLng, 0.0);
      _gameController?.updateEnemiesAroundPlayer(defLlLatLng);
      _loadPois(defaultLng, defaultLat, 250.0);

      if (_sessionManager.state == SessionState.active) {
        _sessionManager.updatePosition(defLlLatLng);
      } else if (_sessionManager.state == SessionState.preview) {
        _gameController?.checkApproach(defLlLatLng);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Simulation GPS activée : [GPS réel désactivé]"),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      _startPositionStream();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Simulation GPS désactivée (Retour au GPS réel)"),
          backgroundColor: Colors.blueGrey,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.activeTrack != oldWidget.activeTrack) {
      _gameController?.handleTrackChanged(widget.activeTrack, _lastKnownPos);
    }

    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        _mapController?.resumeMap();
        _startPositionStream();
      } else {
        _mapController?.pauseMap();
        _positionStreamSubscription?.cancel();
        _positionStreamSubscription = null;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (_mapController == null) return;

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        _isInBackground = true;
        _mapController!.pauseMap();
        // Si aucune session active, on coupe le flux GPS pour économiser la batterie
        if (_sessionManager.state != SessionState.active) {
          _positionStreamSubscription?.cancel();
          _positionStreamSubscription = null;
        }
        break;

      case AppLifecycleState.resumed:
        _isInBackground = false;
        if (widget.isActive) {
          _mapController!.resumeMap();

          // 1. Relance un flux GPS s'il n'était pas actif
          if (_positionStreamSubscription == null) {
            _startPositionStream();
          }

          // 2. Récupère immédiatement la position fraîche au déverrouillage
          _handleResumeCatchUp();
        }
        break;

      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _handleResumeCatchUp() async {
    if (_isSimulatingLocation) return;
    if (!await Geolocator.isLocationServiceEnabled()) return;
    try {
      final freshPos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        ),
      );

      final latLng = LatLng(freshPos.latitude, freshPos.longitude);
      _lastKnownPos = latLng;

      if (_sessionManager.state == SessionState.active) {
        // Au réveil, on met à jour la position et on permet la collecte si on est de retour au premier plan
        final picked = !_isInBackground ? (_gameController?.checkRuneDotPickup(freshPos) ?? false) : false;
        _sessionManager.updatePosition(ll.LatLng(latLng.latitude, latLng.longitude));
        if (picked) {
          HapticFeedback.lightImpact();
        }
      } else {
        // Réévalue l'état du parcours (ex: preview) avec la position réelle actuelle
        _gameController?.evaluatePosition(latLng);
      }
    } catch (e) {
      debugPrint("Erreur récupération GPS au déverrouillage : $e");
    }
  }

  Future<void> _startPositionStream() async {
    if (_isSimulatingLocation) return;
    if (!await Geolocator.isLocationServiceEnabled()) {
      await _positionStreamSubscription?.cancel();
      _positionStreamSubscription = null;
      return;
    }

    await _positionStreamSubscription?.cancel();

    late final LocationSettings locationSettings;

    if (defaultTargetPlatform == TargetPlatform.android) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 1, // 1m : filtre le bruit à l'arrêt sans dégrader la réactivité
        intervalDuration: const Duration(seconds: 1),
        forceLocationManager: false,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: "RuneMap en cours",
          notificationText: "Suivi du parcours actif",
          notificationIcon: AndroidResource(name: 'ic_launcher'),
          enableWakeLock: true, // Garde le CPU éveillé écran éteint
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      locationSettings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 1,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
      );
    } else {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 1,
      );
    }

    _positionStreamSubscription = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(
      (Position position) async {
        if (!mounted) return;

        final currentPos = LatLng(position.latitude, position.longitude);
        double bearing = _lastValidBearing;
        final double speed = position.speed >= 0 ? position.speed : 0.0;

        if (_lastKnownPos != null) {
          final distance = Geolocator.distanceBetween(
            _lastKnownPos!.latitude,
            _lastKnownPos!.longitude,
            position.latitude,
            position.longitude,
          );
          if (speed >= 0.5 && distance > 0.5) {
            bearing = GeoUtils.calculateBearing(_lastKnownPos!, currentPos);
            _lastValidBearing = bearing;
          } else if (position.heading > 0.0 && speed >= 0.5) {
            bearing = position.heading;
            _lastValidBearing = bearing;
          }
        }
        _lastKnownPos = currentPos;

        await _layerManager?.updatePlayerLocation(currentPos, bearing);

        // Mise à jour dynamique des ennemis autour du joueur (apparition et disparition des plus loins)
        _gameController?.updateEnemiesAroundPlayer(ll.LatLng(currentPos.latitude, currentPos.longitude));

        // L'attaque auto des ennemis ne se déclenche que si une session de parcours est active
        final enemy = (_sessionManager.state == SessionState.active)
            ? _gameController?.checkEnemyEncounter(position)
            : null;
        if (enemy != null) {
          _launchBattleForEnemy(enemy);
        }

        logger.w("GPS reçu: ${_sessionManager.state}");

        switch (_sessionManager.state) {
          case SessionState.preview:
            _gameController?.checkApproach(ll.LatLng(currentPos.latitude, currentPos.longitude));
            break;

          case SessionState.active:
            if (_gameController == null) {
              logger.w("GPS reçu en mode active mais _gameController est null !");
              break;
            }
            // Les pac-gommes ne sont ramassées que si l'application est au premier plan (! _isInBackground)
            final picked = !_isInBackground ? _gameController!.checkRuneDotPickup(position) : false;
            logger.i("Rune-dot picked (GPS): $picked (In background: $_isInBackground)");

            _sessionManager.updatePosition(ll.LatLng(currentPos.latitude, currentPos.longitude));
            _gameController?.updateAutoTrackingMode(position, currentPos);

            if (picked && !kDebugMode) {
              if (await Vibration.hasVibrator() == true) {
                // 50ms pour un ramassage de pac-gomme, 200ms pour un level up
                Vibration.vibrate(duration: 50);
              }
            }
            break;

          default:
            break;
        }
      },
      onError: (error) => logger.e("Erreur GPS Stream: $error"),
      cancelOnError: false,
    );
  }

  Future<void> _checkPermissionsAndLoad() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint("Service de localisation désactivé. Arrêt de _checkPermissionsAndLoad.");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    double latitude = 45.64148679622499;
    double longitude = 5.869385986376887;
    const double radiusMeters = 250.0;

    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      try {
        Position? initPos = await Geolocator.getLastKnownPosition();
        initPos ??= await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            timeLimit: Duration(seconds: 5),
          ),
        );

        latitude = initPos.latitude;
        longitude = initPos.longitude;

        if (mounted) {
          setState(() {
            _lastKnownPos = LatLng(latitude, longitude);
          });
          _centerMapOnInitialPosition();
        }

        await _startPositionStream();
      } catch (e) {
        debugPrint("Impossible de récupérer la position GPS initiale : $e");
      }
    }

    await _loadPois(longitude, latitude, radiusMeters);
  }

  Future<void> _loadPois(double longitude, double latitude, double radiusMeters) async {
    try {
      final List<ConnectivityResult> connectivityResult =
      await Connectivity().checkConnectivity();
      if (connectivityResult.isNotEmpty) {
        final pois = await _apiService.getNearbyPois(longitude, latitude, radiusMeters);
        setState(() {
          _pois = pois;
          _isLoading = false;
        });
      } else {
        setState(() {
          _pois = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Erreur POIs : $e');
      setState(() {
        _pois = [];
        _isLoading = false;
      });
    }
  }

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
    _layerManager = MapLayerManager(controller);
    _gameController = MapGameController(
      mapController: controller,
      layerManager: _layerManager!,
      sessionManager: _sessionManager,
      achievementManager: _achievementManager,
      profileManager: widget.profileManager,
    )..initOrbitController(this);

    _gameController!.addListener(_onGameControllerChanged);

    _mapController?.onSymbolTapped.add(_symboleTapped);

    // Rattrapage immédiat si un parcours a été passé au constructeur
    if (widget.activeTrack != null) {
      _gameController!.handleTrackChanged(widget.activeTrack, _lastKnownPos);
    }
  }

  void _symboleTapped(Symbol symbol) {
    if (symbol.data == null) return;
    logger.i("Symbole tapped : ${symbol.data}");
    final dynamic data = symbol.data;
    if (data is Map) {
      final enemyId = data['id']?.toString();
      final enemyTypeName = data['type']?.toString();
      if (enemyId != null && enemyTypeName != null) {
        final enemy = _gameController?.activeEnemies.firstWhere(
          (e) => e.id == enemyId,
          orElse: () => Enemy(id: '', type: EnemyType.values.first, position: const ll.LatLng(0, 0)),
        );

        if (enemy != null && enemy.id.isNotEmpty) {
          _gameController?.removeEnemy(enemy);
          _launchBattleForEnemy(enemy);
          return;
        }
      }
    }

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: 100,
        child: Center(
          child: Text(symbol.data is Map ? (symbol.data as Map)['title']?.toString() ?? '' : ''),
        ),
      ),
    );
  }

  Future<void> _launchBattleForEnemy(Enemy enemy) async {
    if (await Vibration.hasVibrator() == true && !kDebugMode) {
      Vibration.vibrate(duration: 300);
    }
    if (!mounted) return;
    final bool? defeated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BattleScreen(enemyType: enemy.type),
      ),
    );
    if (defeated == true) {
      final newlyUnlocked = await _achievementManager.evaluateEnemyKilled(profileManager: widget.profileManager);
      if (!mounted) return;
      for (final Achievement badge in newlyUnlocked) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.surface,
            content: Row(
              children: [
                Icon(badge.icon, color: Theme.of(context).colorScheme.secondary),
                const SizedBox(width: 12),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("SUCCÈS DÉBLOQUÉ !", style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.bold, fontSize: 11)),
                    Text(badge.title, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          content: Row(
            children: [
              Icon(Icons.flash_on, color: Theme.of(context).colorScheme.secondary),
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("ESPRIT VAINCU !", style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.bold, fontSize: 11)),
                  Text("+50 XP gagnés !", style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _onStyleLoaded() async {
    try {
      // 1. Enregistrement des icônes dans le style MapLibre
      final markerBytes = (await rootBundle.load('assets/icons/marker.png')).buffer.asUint8List();
      final flagBytes = await svgToPngBytes('assets/icons/flag.svg', width: 128, height: 128);
      final runeDotBytes = (await rootBundle.load('assets/icons/rune_dot.png')).buffer.asUint8List();
      final avatarBytes = (await rootBundle.load('assets/icons/runeCircle.png')).buffer.asUint8List();

      final earthBytes = (await rootBundle.load('assets/icons/earth.png')).buffer.asUint8List();
      final etherBytes = (await rootBundle.load('assets/icons/ether.png')).buffer.asUint8List();
      final fireBytes = (await rootBundle.load('assets/icons/fire.png')).buffer.asUint8List();
      final waterBytes = (await rootBundle.load('assets/icons/water.png')).buffer.asUint8List();

      await _mapController?.addImage('rune-dot-icon', runeDotBytes);
      await _mapController?.addImage('track-flag', flagBytes, true);
      await _mapController?.addImage('custom-marker', markerBytes);
      await _mapController?.addImage('player-avatar-icon', avatarBytes);

      await _mapController?.addImage('enemy-earth-icon', earthBytes);
      await _mapController?.addImage('enemy-ether-icon', etherBytes);
      await _mapController?.addImage('enemy-fire-icon', fireBytes);
      await _mapController?.addImage('enemy-water-icon', waterBytes);
    } catch (e) {
      debugPrint("Erreur chargement icônes MapLibre : $e");
    }

    if (_lastKnownPos != null) {
      await _layerManager?.displayPlayerLocation(_lastKnownPos!, _lastValidBearing);
    }

    // 2. Affichage des POIs si déjà chargés
    if (_pois.isNotEmpty) {
      await _layerManager?.displayPois(_pois);
    }

    // 3. Gestion de la caméra selon la présence d'un parcours
    if (widget.activeTrack != null) {
      // Phase PREVIEW : charge le tracé, les gommes, et lance l'orbite de présentation
      await _gameController?.handleTrackChanged(widget.activeTrack, _lastKnownPos);
      if (_lastKnownPos != null) {
        _gameController?.initEnemies(ll.LatLng(_lastKnownPos!.latitude, _lastKnownPos!.longitude));
      }
    } else {
      // Mode exploration libre : centrage simple à plat
      if (_lastKnownPos != null) {
        _centerMapOnInitialPosition();
        _gameController?.initEnemies(ll.LatLng(_lastKnownPos!.latitude, _lastKnownPos!.longitude));
      }
    }

    // 4. Téléchargement hors-ligne en arrière-plan
    unawaited(_mapOfflineService.downloadMapRegion());
  }

  void _handleStopSession() {
    _mapController?.updateMyLocationTrackingMode(MyLocationTrackingMode.none);
    _layerManager?.clearPlayerLocation();
    _gameController?.handleTrackChanged(null, _lastKnownPos);
    widget.onTrackCleared?.call();
    setState(() {});
  }

  


  PreferredSizeWidget? _buildAppBarBottom() {
    final bool noInternet = !_connectivityService.isConnected;
    final bool noGps = !_locationStatusService.isGpsEnabled;

    if (!noInternet && !noGps) return null;

    return PreferredSize(
      preferredSize: Size.fromHeight((noInternet && noGps) ? 72.0 : 36.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (noInternet)
            Container(
              height: 36,
              color: Colors.orange.shade800,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cloud_off, size: 18, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Connexion Internet indisponible',
                      style: TextStyle(color: Colors.white, fontSize: 13)),
                ],
              ),
            ),
          if (noGps)
            Container(
              height: 36,
              color: Colors.red.shade700,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_off, size: 18, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Signal GPS indisponible',
                      style: TextStyle(color: Colors.white, fontSize: 13)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  AppBar _buildAppBar() {
    final runeTheme = Theme.of(context).extension<RuneThemeExtension>()!;
    final sessionState = _sessionManager.state;
    final bool isInSession =
        sessionState == SessionState.active || sessionState == SessionState.paused;
    final bool isInPreview = sessionState == SessionState.preview;
    final bool isPaused = sessionState == SessionState.paused;

    return AppBar(
      elevation: 0,
      centerTitle: true,
      title: isInSession && widget.activeTrack != null
          ? Text(widget.activeTrack!.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20,fontWeight: FontWeight.bold, letterSpacing: 1.5))
          : const Text('RuneMap',style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
      bottom: _buildAppBarBottom(),
      actions: [
        if (isInSession && !isInPreview)
          IconButton(
            onPressed: isPaused ? _sessionManager.resumeSession : _sessionManager.pauseSession,
            icon: Icon(isPaused ? Icons.play_arrow : Icons.pause),
          ),
        if (isInSession || isInPreview)
          IconButton(onPressed: _handleStopSession, icon: const Icon(Icons.stop)),
        
        if(!isInSession)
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
        if (kDebugMode)
          IconButton(
            icon: Icon(
              _showDebugButtons ? Icons.bug_report : Icons.bug_report_outlined,
              color: _showDebugButtons ? Colors.green : Colors.grey.withValues(alpha: 0.5),
              size: 20,
            ),
            tooltip: _showDebugButtons ? 'Masquer boutons debug' : 'Afficher boutons debug',
            onPressed: () {
              setState(() {
                _showDebugButtons = !_showDebugButtons;
              });
            },
          )
      ],
    );
  }

  String _formatDistance(double? meters) {
    if (meters == null || meters <= 0) return '0 m';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      floatingActionButton: FloatingActionButton(
        onPressed: _resetCamera,
        child: const Icon(Icons.my_location),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Listener(
        onPointerDown: (_) =>_gameController?.stopOrbitAnimation(_lastKnownPos),
        child: Stack(
          children: [
            MapLibreMap(
              onMapCreated: _onMapCreated,
              onStyleLoadedCallback: _onStyleLoaded,
              compassEnabled: false,
              initialCameraPosition: const CameraPosition(
                target: LatLng(45.64148679622499, 5.869385986376887),
                zoom: 15.0,
                tilt: 60.0,
                bearing: 0.0,
              ),
              styleString:  'https://tiles.openfreemap.org/styles/liberty',
              myLocationEnabled: false,
              myLocationTrackingMode: MyLocationTrackingMode.none,
            ),
            if (_sessionManager.state != SessionState.idle)
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 14, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('TEMPS',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                      letterSpacing: 0.5)),
                              const SizedBox(height: 2),
                              SessionStopwatch(sessionManager: _sessionManager),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text('PARCOURU',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                      letterSpacing: 0.5)),
                              const SizedBox(height: 2),
                              Text(_formatDistance(_sessionManager.distanceCovered),
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.onSurface)),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('RESTANT',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                      letterSpacing: 0.5)),
                              const SizedBox(height: 2),
                              Text(_formatDistance(_sessionManager.distanceRemaining),
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.onSurface)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (_sessionManager.progressPercentage).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2196F3)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (kDebugMode && _showDebugButtons)
              Positioned(
                top: 70,
                left: 16,
                child: Column(
                children: [
                  FloatingActionButton.small(
                  heroTag: 'debug_finish_btn',
                  backgroundColor: Colors.purple,
                  onPressed: () {
                    _sessionManager.forceCompleteForDebug();
                  },
                  child: const Icon(Icons.flag_rounded, color: Colors.white),
                ),
                  FloatingActionButton.small(
                    heroTag: 'debug_mock_btn',
                    backgroundColor: Colors.blueGrey,
                    onPressed: () {
                      _gameController?.forceMockWalkingForDebug();
                    },
                    child: const Icon(Icons.directions_walk, color: Colors.white),
                  ),

                  FloatingActionButton.small(
                    heroTag: 'debug_spawn_enemy_btn',
                    backgroundColor: Colors.redAccent,
                    onPressed: () {
                      if (_lastKnownPos != null) {
                        final enemy = _gameController?.spawnEnemyNear(ll.LatLng(_lastKnownPos!.latitude, _lastKnownPos!.longitude));
                        if (enemy != null) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BattleScreen(enemyType: enemy.type),
                            ),
                          );
                        }
                      }
                    },
                    child: const Icon(Icons.pest_control_rounded, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  FloatingActionButton.small(
                    heroTag: 'debug_simulate_default_btn',
                    backgroundColor: _isSimulatingLocation ? Colors.green : Colors.blueGrey,
                    onPressed: _toggleDefaultLocationSimulationForDebug,
                    tooltip: _isSimulatingLocation ? 'Simulation(ACTIVE)' : 'Simuler position',
                    child: Icon(
                      _isSimulatingLocation ? Icons.location_off : Icons.location_on,
                      color: Colors.white,
                    ),
                  ),

                ])
              ),
          ],
        ),
      ),
    );
  }
}