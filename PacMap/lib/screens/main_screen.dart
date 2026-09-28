import 'package:flutter/material.dart';
import 'package:pacmap/models/track.dart';
import 'package:pacmap/screens/map_screen.dart';
import 'package:pacmap/screens/tracks_screen.dart';

class MainScreen extends StatefulWidget{
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>{
  int _currentIndex = 0;
  Track? _activeTrack;

  @override
  void initState() {
    super.initState();
  }

  void _handleTrackSelected(Track track){
    setState(() {
      _activeTrack = track;
      _currentIndex = 0;
    });



  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          MapScreen(activeTrack: _activeTrack),
          TracksScreen(onTrackSelected: _handleTrackSelected),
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