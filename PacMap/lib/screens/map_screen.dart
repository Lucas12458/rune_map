import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:pacmap/models/point_of_interest.dart';
import 'package:pacmap/models/track.dart';
import 'package:pacmap/services/api_service.dart';
import 'package:pacmap/services/track_session_manager.dart';
import 'package:pacmap/utils/geo_utils.dart';

class MapScreen extends StatefulWidget {
  final Track? activeTrack;
  const MapScreen({
    super.key,
    this.activeTrack
  });

  @override
  State<MapScreen> createState() => _MapScreenState() ;
}

class _MapScreenState extends State<MapScreen> with SingleTickerProviderStateMixin {
  AnimationController? _orbitController;
  Animation<double>? _orbitAnimation;

  final ApiService _apiService = ApiService();
  MapLibreMapController? _mapController;


  final TrackSessionManager _trackSessionManager  = TrackSessionManager();

  StreamSubscription<Position>? _streamPos;

  List<PointOfInterest> _pois = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );

    _checkPermissionsAndLoad();
  }

  @override
  void dispose() {
    _orbitController?.dispose();
    super.dispose();
  }
  void _startOrbitAnimation(LatLng startPoint,LatLng centerPoint, double zoomLevel) {
    _orbitController?.stop();
    _orbitController?.reset();

    // Vitesse lente : par exemple 20 secondes pour un tour complet
    _orbitController?.duration = const Duration(seconds: 15);

    final double startBearing = GeoUtils.calculateBearing(startPoint,centerPoint);

    // Vitesse constante grâce à Curves.linear
    _orbitAnimation = Tween<double>(
      begin: startBearing,
      end: startBearing + 360.0,
    ).animate(
      CurvedAnimation(
        parent: _orbitController!,
        curve: Curves.linear,
      ),
    );

    _orbitAnimation?.addListener(() {
      if (!mounted || _mapController == null) return;

      _mapController!.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: centerPoint,
            zoom: zoomLevel,
            tilt: 50.0,
            bearing: _orbitAnimation!.value % 360.0,
          ),
        ),
      );
    });


    // Lance l'animation
    _orbitController?.forward();
  }

  @override
  didUpdateWidget(covariant MapScreen oldWidget){
    super.didUpdateWidget(oldWidget);
    if (widget.activeTrack != null && widget.activeTrack != oldWidget.activeTrack){
      _mapController?.clearLines();
      _displayTrackOnMap();
    }

  }

  Future<void> _checkPermissionsAndLoad() async {
    // 1. Demande de permission GPS
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    // 2. Coordonnées par défaut en cas de refus / simulateur
    double latitude = 45.64148679622499;
    double longitude = 5.869385986376887;
    const double radiusMeters = 2000.0;

    // 3. Si la permission est accordée, on prend la vraie position GPS
    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
        latitude = position.latitude;
        longitude = position.longitude;
      } catch (e) {
        // Si le GPS met du temps à fixer ou échoue, on garde les valeurs par défaut
      }
    }

    // 4. Chargement des données de l'API
    await _loadPois(longitude, latitude, radiusMeters);

    // 5. Affichage sur la carte si le style est déjà prêt
    await _displayPoisOnMap();
  }


  Future<void> _loadPois(double longitude,double latitude,double radiusMeters) async{
    try{
      final pois = await _apiService.getNearbyPois(longitude, latitude, radiusMeters);
      setState(() {
        _pois = pois;
        _isLoading = false;

      });
    } catch(e){
      debugPrint('Erreur : $e');
    }
  }


  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
    _mapController?.onSymbolTapped.add(_symboleTapped);
  }

  void _symboleTapped(Symbol symbol){
    if(symbol.data != null){

      showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (BuildContext context){
          return SizedBox(
            height: 100,
            child: Center(
              child: Column(
                mainAxisAlignment: .center,
                mainAxisSize: .min,
                children: <Widget>[
                  Text(symbol.data?['title']),

                ],
              ),
            ),
          );

          },
      );

    }


  }



  Future<void> _onStyleLoaded() async{
    // Appelé quand le fond vectoriel a fini de charger
    final byteData = await rootBundle.load('assets/icons/marker.png');
    final bytes = byteData.buffer.asUint8List();

    await _mapController?.addImage('custom-marker', bytes);

    await _displayPoisOnMap();

    if(widget.activeTrack != null){
      _displayTrackOnMap();
    }

  }

  void _displayTrackOnMap() async {
    if (_mapController == null || widget.activeTrack == null) return;

    if (widget.activeTrack ?.routeGeometry != null) {

        final geometry = widget.activeTrack ?.routeGeometry!
            .map((pt) => LatLng(pt.latitude, pt.longitude))
            .toList();

        _mapController!.addLine(
          LineOptions(
            geometry: geometry,
            lineColor: "#2196F3",
            lineWidth: 5.0,
            lineOpacity: 0.85,
          ),
        );
        if (geometry!.isNotEmpty) {
          // Calcule la zone englobante

          final bounds = GeoUtils.calculateBounds(geometry);

          final center = LatLng(
            (bounds.southwest.latitude + bounds.northeast.latitude) / 2,
            (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
          );

          _startOrbitAnimation(geometry.first,center, 15.5);

          await _orbitController?.forward();

          if (!mounted || _mapController == null) return;

          final double initialBearing = geometry.length >= 2
              ? GeoUtils.calculateBearing(geometry[0], geometry[1])
              : 0.0;

          _mapController?.animateCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: geometry.first,
                  zoom: 18,
                tilt: 55.0,
                bearing: initialBearing
              )
            )
          );
        }
      }
    }

  Future<void> _displayPoisOnMap() async {
    final controller = _mapController;
    if (controller == null) return;

    await controller.clearSymbols();

    for (final poi in _pois) {
      await controller.addSymbol(
        SymbolOptions(
          geometry: LatLng(poi.position.latitude, poi.position.longitude),
          iconImage: 'custom-marker',
          iconSize: 0.8,
          iconAnchor: 'bottom',
        ),
        {
          'id': poi.id,
          'title': poi.name,
          'type' : poi.type,
          'description': poi.description
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text('PacMap'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Listener(onPointerDown: (_) {
        if (_orbitController?.isAnimating ?? false) {
          _orbitController?.stop();
        }
      },
        child: MapLibreMap(
          onMapCreated: _onMapCreated,
          onStyleLoadedCallback: _onStyleLoaded,
          initialCameraPosition: const CameraPosition(
            target: LatLng(45.64148679622499, 5.869385986376887),
            zoom: 15.0,
            tilt: 50.0, // <-- L'inclinaison 3D (0 à 60 degrés)
            bearing: 0.0, // Orientation (boussole)
          ),
          styleString: 'https://tiles.openfreemap.org/styles/liberty',
          myLocationEnabled: true, // Affiche automatiquement le point bleu GPS
          myLocationTrackingMode: MyLocationTrackingMode.trackingCompass,
        ),
      )

      ,
    );
  }
}