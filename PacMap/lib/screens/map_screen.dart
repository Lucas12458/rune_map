import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:pacmap/models/point_of_interest.dart';
import 'package:pacmap/models/track.dart';
import 'package:pacmap/services/api_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final ApiService _apiService = ApiService();
  MapLibreMapController? _mapController;
  List<Track> _tracks = [];
  List<PointOfInterest> _pois = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndLoad();
  }

  Future<void> _checkPermissionsAndLoad() async {
    // 1. Demande de permission GPS
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    // 2. Chargement des données de l'API
    await _loadTracks();
  }

  Future<void> _loadTracks() async {
    try {
      final tracks = await _apiService.getTracks();
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });
      // Si la carte est déjà prête, on dessine les tracés
      _displayTracksOnMap();
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint('Erreur réseau : $e');
    }
  }

  Future<void> _loadPois(double longitude,double latitude,double radiusMeters) async{
    try{
      final pois = await _apiService.getNearbyPois(longitude, latitude, radiusMeters);
      setState(() {
        _pois = pois;

      });
    } catch(e){
      debugPrint('Erreur : $e');
    }
  }


  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
  }

  void _onStyleLoaded() {
    // Appelé quand le fond vectoriel a fini de charger
    _displayTracksOnMap();
  }

  void _displayTracksOnMap() {
    if (_mapController == null || _tracks.isEmpty) return;

    for (final track in _tracks) {
      if (track.routeGeometry != null && track.routeGeometry!.isNotEmpty) {
        // MapLibre utilise son propre type LatLng
        final geometry = track.routeGeometry!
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
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : MapLibreMap(
        onMapCreated: _onMapCreated,
        onStyleLoadedCallback: _onStyleLoaded,
        initialCameraPosition: const CameraPosition(
          target: LatLng(45.6980, 5.8860), // Aix-les-Bains
          zoom: 15.0,
          tilt: 50.0, // <-- L'inclinaison 3D (0 à 60 degrés)
          bearing: 0.0, // Orientation (boussole)
        ),
        styleString: ' https://tiles.openfreemap.org/styles/liberty',
        myLocationEnabled: true, // Affiche automatiquement le point bleu GPS
        myLocationTrackingMode: MyLocationTrackingMode.trackingCompass,
      ),
    );
  }
}