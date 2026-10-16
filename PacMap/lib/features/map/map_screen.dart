import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:logger/logger.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:pacmap/features/map/services/map_layer_manager.dart';

import '../../../../models/point_of_interest.dart';
import '../../../../models/track.dart';
import '../../../../services/api_service.dart';
import '../../../../services/connectivity_service.dart';
import '../../../../services/location_status_service.dart';
import '../../../../services/map_offline_service.dart';

import '../../services/track_session_manager.dart';
import '../../utils/image_converter.dart';
import '../../widgets/end_sheet.dart';
import '../../widgets/session_stopwatch.dart';
import 'controller/map_game_controller.dart';

final logger = Logger(
  printer: PrettyPrinter(
    methodCount: 0,
    colors: true,
    printEmojis: false,
  ),
);

class MapScreen extends StatefulWidget {
  final Track? activeTrack;
  final bool isActive;
  final TrackSessionManager sessionManager;
  final VoidCallback? onTrackCleared;

  const MapScreen({
    super.key,
    this.activeTrack,
    this.isActive = true,
    required this.sessionManager,
    this.onTrackCleared,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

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
  LatLng? _lastKnownPos;

  TrackSessionManager get _sessionManager => widget.sessionManager;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _connectivityService.init();
    _connectivityService.addListener(_onConnectivityChanged);

    _locationStatusService.init();
    _locationStatusService.addListener(_onLocationStatusChanged);

    _sessionManager.addListener(_onSessionStateChanged);

    _checkPermissionsAndLoad();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionStreamSubscription?.cancel();
    _gameController?.dispose();
    _connectivityService.removeListener(_onConnectivityChanged);
    _connectivityService.dispose();
    _locationStatusService.removeListener(_onLocationStatusChanged);
    super.dispose();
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
    if (!_isLoading && _locationStatusService.isGpsEnabled && _lastKnownPos == null) {
      await _checkPermissionsAndLoad();
      if (!mounted) return;
      _resetCamera();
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
        EndSheet.show(
          context,
          score: 10,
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
        tilt: 55.0,
        zoom: 18.0,
      );
    } else {
      // Repérage libre : zoom 16.0 et inclinaison modérée (45°)
      await _gameController?.enableTrackingCamera(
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

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.activeTrack != oldWidget.activeTrack) {
      _gameController?.handleTrackChanged(widget.activeTrack, _lastKnownPos);
    }

    if (widget.isActive != oldWidget.isActive) {
      if (widget.isActive) {
        _mapController?.resumeMap();
        if (_positionStreamSubscription?.isPaused ?? false) {
          _positionStreamSubscription?.resume();
        }
      } else {
        _mapController?.pauseMap();
        _positionStreamSubscription?.pause();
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
        _mapController!.pauseMap();
        _positionStreamSubscription?.pause();
        break;
      case AppLifecycleState.resumed:
        if (widget.isActive) {
          _mapController!.resumeMap();
          _positionStreamSubscription?.resume();
        }
        break;
      case AppLifecycleState.detached:
        break;
    }
  }


  Future<void> _checkPermissionsAndLoad() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    double latitude = 45.64148679622499;
    double longitude = 5.869385986376887;
    const double radiusMeters = 250.0;

    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      try {
        Position? initPos = await Geolocator.getLastKnownPosition();
        initPos ??= await Geolocator.getCurrentPosition(
          timeLimit: const Duration(seconds: 5),
        );

        latitude = initPos.latitude;
        longitude = initPos.longitude;

        if (mounted) {
          setState(() {
            _lastKnownPos = LatLng(latitude, longitude);
          });
          _centerMapOnInitialPosition();
        }

        late final LocationSettings locationSettings;

        if (defaultTargetPlatform == TargetPlatform.android) {
          locationSettings = AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 1, // 1m : filtre le bruit à l'arrêt sans dégrader la réactivité
            intervalDuration: const Duration(seconds: 1),
            forceLocationManager: false,
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: "PacMap en cours",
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
        await _positionStreamSubscription?.cancel();_positionStreamSubscription = Geolocator.getPositionStream(
          locationSettings: locationSettings,
        ).listen(
              (Position position) {
            if (!mounted) return;

            final currentPos = LatLng(position.latitude, position.longitude);
            _lastKnownPos = currentPos;

            logger.w("GPS reçu: ${_sessionManager.state}");

            switch (_sessionManager.state) {
              case SessionState.preview:
                _gameController?.checkApproach(ll.LatLng(currentPos.latitude, currentPos.longitude));
                break;

              case SessionState.active:
                final picked = _gameController?.checkPacDotPickup(position) ?? false;
                logger.i("Pac-dot picked: $picked");

                _sessionManager.updatePosition(ll.LatLng(currentPos.latitude, currentPos.longitude));
                _gameController?.updateAutoTrackingMode(position);

                if (picked) {
                  HapticFeedback.lightImpact();
                }
                break;

              default:
                break;
            }
          },
          onError: (error) => logger.e("Erreur GPS Stream: $error"),
          cancelOnError: false,
        );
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
    )..initOrbitController(this);

    _mapController?.onSymbolTapped.add(_symboleTapped);

    // Rattrapage immédiat si un parcours a été passé au constructeur
    if (widget.activeTrack != null) {
      _gameController!.handleTrackChanged(widget.activeTrack, _lastKnownPos);
    }
  }

  void _symboleTapped(Symbol symbol) {
    if (symbol.data == null) return;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: 100,
        child: Center(
          child: Text(symbol.data?['title'] ?? ''),
        ),
      ),
    );
  }

  Future<void> _onStyleLoaded() async {
    try {
      // 1. Enregistrement des icônes dans le style MapLibre
      final markerBytes = (await rootBundle.load('assets/icons/marker.png')).buffer.asUint8List();
      final flagBytes = await svgToPngBytes('assets/icons/flag.svg', width: 128, height: 128);
      final pacDotBytes = (await rootBundle.load('assets/icons/pac_dot2.png')).buffer.asUint8List();

      await _mapController?.addImage('pac-dot-icon', pacDotBytes);
      await _mapController?.addImage('track-flag', flagBytes, true);
      await _mapController?.addImage('custom-marker', markerBytes);
    } catch (e) {
      debugPrint("Erreur chargement icônes MapLibre : $e");
    }

    // 2. Affichage des POIs si déjà chargés
    if (_pois.isNotEmpty) {
      await _layerManager?.displayPois(_pois);
    }

    // 3. Gestion de la caméra selon la présence d'un parcours
    if (widget.activeTrack != null) {
      // Phase PREVIEW : charge le tracé, les gommes, et lance l'orbite de présentation
      await _gameController?.handleTrackChanged(widget.activeTrack, _lastKnownPos);
    } else {
      // Mode exploration libre : centrage simple à plat
      if (_lastKnownPos != null) {
        _centerMapOnInitialPosition();
      }
    }

    // 4. Téléchargement hors-ligne en arrière-plan
    unawaited(_mapOfflineService.downloadMapRegion());
  }

  void _handleStopSession() {
    _mapController?.updateMyLocationTrackingMode(MyLocationTrackingMode.none);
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
    final sessionState = _sessionManager.state;
    final bool isInSession =
        sessionState == SessionState.active || sessionState == SessionState.paused;
    final bool isInPreview = sessionState == SessionState.preview;
    final bool isPaused = sessionState == SessionState.paused;

    return AppBar(
      centerTitle: true,
      title: isInSession && widget.activeTrack != null
          ? Text(widget.activeTrack!.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20))
          : const Text('PacMap'),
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
          IconButton(onPressed: null, icon: const Icon(Icons.portrait))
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
              styleString: 'https://tiles.openfreemap.org/styles/liberty',
              myLocationEnabled: true,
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 14, offset: Offset(0, 4)),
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
                              const Text('TEMPS',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black45,
                                      letterSpacing: 0.5)),
                              const SizedBox(height: 2),
                              SessionStopwatch(sessionManager: _sessionManager),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text('PARCOURU',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black45,
                                      letterSpacing: 0.5)),
                              const SizedBox(height: 2),
                              Text(_formatDistance(_sessionManager.distanceCovered),
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87)),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('RESTANT',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black45,
                                      letterSpacing: 0.5)),
                              const SizedBox(height: 2),
                              Text(_formatDistance(_sessionManager.distanceRemaining),
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87)),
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
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2196F3)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // Dans le Stack de ton MapScreen :
            if (kDebugMode)
              Positioned(
                top: 50,
                left: 16,
                child: FloatingActionButton.small(
                  heroTag: 'debug_finish_btn',
                  backgroundColor: Colors.purple,
                  onPressed: () {
                    _sessionManager.forceCompleteForDebug();
                  },
                  child: const Icon(Icons.flag_rounded, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}