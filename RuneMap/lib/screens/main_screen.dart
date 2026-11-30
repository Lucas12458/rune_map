import 'package:flutter/material.dart';
import 'package:runemap/features/achievement/achievement_screen.dart';
import 'package:runemap/models/track.dart';
import 'package:runemap/features/map/map_screen.dart';
import 'package:runemap/screens/tracks_screen.dart';

import '../services/profile_manager.dart';
import '../services/track_session_manager.dart';

/// Écran principal conteneur gérant la navigation par onglets (Carte, Parcours, Succès)
/// et l'état de la session active.
class MainScreen extends StatefulWidget{

  final ProfileManager profileManager;


  const MainScreen({super.key, required this.profileManager});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>{
  int _currentIndex = 0;
  Track? _activeTrack;

  final TrackSessionManager _sessionManager = TrackSessionManager();

  @override
  void initState() {
    super.initState();
  }

  void _handleTrackSelected(Track track){
    setState(() {
      _activeTrack = track;
      _sessionManager.initPreview(track);
      _currentIndex = 0;
    });

  }

  @override
  void dispose(){
    _sessionManager.dispose();
    super.dispose();


  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          MapScreen(activeTrack: _activeTrack,isActive: _currentIndex == 0,sessionManager: _sessionManager,onTrackCleared: () {
            setState(() {
              _activeTrack = null;
            });
          }, profileManager: widget.profileManager,),
          TracksScreen(onTrackSelected: _handleTrackSelected,sessionManager: _sessionManager,profileManager: widget.profileManager),

          AchievementScreen(profileManager: widget.profileManager)
        ],),
      
      bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (int index) {
            setState(() {
              _currentIndex = index;
            });
          },
          destinations: [
            NavigationDestination(icon: Icon(Icons.map), label: 'Carte'),
            NavigationDestination(icon: Icon(Icons.route), label: 'Parcours'),
            NavigationDestination(icon: Icon(Icons.workspace_premium), label: 'Exploits')

          ]),
    );

  }

}