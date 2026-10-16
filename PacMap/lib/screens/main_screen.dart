import 'package:flutter/material.dart';
import 'package:pacmap/models/track.dart';
import 'package:pacmap/features/map/map_screen.dart';
import 'package:pacmap/screens/tracks_screen.dart';

import '../services/track_session_manager.dart';

class MainScreen extends StatefulWidget{
  const MainScreen({super.key});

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
              _activeTrack = null; // <-- Le parent remet sa variable à null
            });
          },),
          TracksScreen(onTrackSelected: _handleTrackSelected,sessionManager: _sessionManager),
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
            NavigationDestination(icon: Icon(Icons.route), label: 'Parcours')
          ]),
    );

  }

}