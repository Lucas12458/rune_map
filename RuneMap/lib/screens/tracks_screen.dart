import 'package:flutter/material.dart';
import '../features/user/user_screen.dart';
import '../models/track.dart';
import '../services/api_service.dart';
import '../services/connectivity_service.dart';
import '../services/location_status_service.dart';
import '../services/profile_manager.dart';
import '../services/track_session_manager.dart';
import '../theme/theme_controller.dart';

/// Écran listant les parcours disponibles et permettant de lancer leur sélection.
class TracksScreen extends StatefulWidget{
  final void Function(Track) onTrackSelected;
  final TrackSessionManager sessionManager;
  final ProfileManager profileManager;

  const TracksScreen(
      {
        super.key,
        required this.onTrackSelected,
        required this.sessionManager,
        required this.profileManager,
      });


  @override
  State<TracksScreen> createState() => _TracksScreenState();
}


class _TracksScreenState extends State<TracksScreen> {
  final ApiService _apiService = ApiService();

  final ConnectivityService _connectivityService = ConnectivityService();

  final LocationStatusService _locationStatusService = LocationStatusService();

  TrackSessionManager get _sessionManager => widget.sessionManager;



  bool _isLoading = false;
  List<Track> _tracks = [];

  @override
  void initState() {
    super.initState();
    _connectivityService.init();
    _connectivityService.addListener(_onConnectivityChanged);

    _locationStatusService.init();
    _locationStatusService.addListener(_onLocationStatusChanged);
    _loadTracks();

  }


  Future<void> _loadTracks() async {
    try {
      _isLoading = true;
      final tracks = await _apiService.getTracks();
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });
      // Si la carte est déjà prête, on dessine les tracés
      //_displayTrackOnMap();
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint('Erreur réseau : $e');
    }
  }

  void _onConnectivityChanged(){
    if (!mounted) return;
    setState(() {});

    if(!_isLoading && _connectivityService.isConnected && _tracks.isEmpty){
      _loadTracks();
    }
  }

  void _onLocationStatusChanged(){
    if (!mounted) return;
    setState(() {});
  }

  PreferredSizeWidget? _buildAppBarBottom() {
    final bool noInternet = !_connectivityService.isConnected;
    final bool noGps = !_locationStatusService.isGpsEnabled;

    if (!noInternet && !noGps) return null;

    // Hauteur ajustée selon le nombre de bandeaux actifs (36px par ligne)
    final double height = (noInternet && noGps) ? 72.0 : 36.0;

    return PreferredSize(
      preferredSize: Size.fromHeight(height),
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
                  Text(
                    'Connexion Internet indisponible',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),
          if (noGps)
            Container(
              height: 36,
              color: Colors.red.shade700,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.location_off, size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text(
                    'Signal GPS indisponible',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTrackButton(Track track) {
    final sessionState = _sessionManager.state;
    final bool isCurrentTrack = _sessionManager.currentTrack?.id == track.id;
    final bool hasActiveSession = sessionState != SessionState.idle;

    // Cas 1 : Aucune session en cours -> Bouton Démarrer standard
    if (!hasActiveSession) {
      return ElevatedButton.icon(
        onPressed: () => widget.onTrackSelected(track),
        icon: const Icon(Icons.play_arrow),
        label: const Text('Démarrer'),
      );
    }

    // Cas 2 : C'est précisément ce parcours qui est dans la session
    if (isCurrentTrack) {
      switch (sessionState) {
        case SessionState.preview:
          return FilledButton.tonalIcon(
            onPressed: () => widget.onTrackSelected(track),
            icon: const Icon(Icons.map),
            label: const Text('Voir sur la carte'),
          );

        case SessionState.active:
          return ElevatedButton.icon(
            onPressed: () {
              _sessionManager.pauseSession();
              setState(() {});
            },
            icon: const Icon(Icons.pause),
            label: const Text('Pause'),
          );

        case SessionState.paused:
          return ElevatedButton.icon(
            onPressed: () {
              _sessionManager.resumeSession();
              setState(() {});
            },
            icon: const Icon(Icons.play_arrow),
            label: const Text('Reprendre'),
          );

        case SessionState.completed:
          return const Chip(
            avatar: Icon(Icons.check, color: Colors.green),
            label: Text('Terminé'),
          );

        case SessionState.idle:
          break;
      }
    }

    // Cas 3 : Une session tourne sur un AUTRE parcours -> Désactiver pour ce parcours
    return OutlinedButton(
      onPressed: null, // Bouton grisé
      child: const Text('Session en cours'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: Text('Parcours',style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        actions: [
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
        )],
        bottom: _buildAppBarBottom(),
      ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _tracks.isEmpty
              ? const Center(child: Text('Aucun parcours disponible'))
            : ListView.builder(itemCount: _tracks.length,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0) ,
            itemBuilder: (context, index) {
              final track = _tracks[index];
              return Card(
                child:
                    Column(children: [
                      Padding(padding: const EdgeInsets.all(16.0),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track.title,style: Theme.of(context).textTheme.titleLarge,),
                            const SizedBox(height: 8.0,),
                            Text(track.description ?? 'Aucune description disponible',style: Theme.of(context).textTheme.bodyLarge),
                            const SizedBox(height: 10.0,),
                            Row(children: [
                              Text('${(track.distanceMeters! / 1000).toStringAsFixed(1)} km',style: Theme.of(context).textTheme.bodyLarge),
                              const SizedBox(width: 16),
                              Text(_formatDuration(track.durationMinutes),style: Theme.of(context).textTheme.bodyLarge),
                            ],),

                          ],),
                      ),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.bolt, color: Theme.of(context).colorScheme.secondary, size: 20),
                              const SizedBox(width: 4.0),
                              Text(
                                '${track.rewardXp} XP',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.secondary,
                                ),
                              ),
                            ],
                          ),
                        _buildTrackButton(track),
                      ],),)
                    ],)
                    );


            }),




    );



  }

  String _formatDuration(int? totalMinutes) {
    if (totalMinutes == null || totalMinutes <= 0) {
      return '--';
    }

    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    if (hours == 0) {
      return '$minutes min';
    }

    if (minutes == 0) {
      return '${hours}h';
    }

    // padLeft permet d'afficher 1h05 au lieu de 1h5
    final minutesPadded = minutes.toString().padLeft(2, '0');
    return '${hours}h$minutesPadded';
  }



}