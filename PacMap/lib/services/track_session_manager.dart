
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/track.dart';

enum SessionState {idle,preview,active,paused,completed}

class TrackSessionManager extends ChangeNotifier{
  SessionState _state = SessionState.idle;
  double _distanceCovered = 0.0;
  double _distanceRemaining = 0.0;
  int _currentWaypointIndex = 0;

  final Stopwatch _stopwatch = Stopwatch();


  List<LatLng> _coordinates = [];

  LatLng? _lastKnownPos;



  SessionState get state => _state;
  Duration get elapsedTime => _stopwatch.elapsed;
  double get distanceCovered => _distanceCovered;
  double get distanceRemaining => _distanceRemaining;
  int get currentWaypointIndex => _currentWaypointIndex;
  double get progressPercentage => _coordinates.isEmpty ? 0.0 : _currentWaypointIndex / _coordinates.length;
  LatLng? get nextTargetPoint => _coordinates.isEmpty || _currentWaypointIndex >= _coordinates.length ? null : _coordinates[_currentWaypointIndex];


  void initPreview(Track track){
    _distanceCovered = 0.0;
    _distanceRemaining = track.distanceMeters ?? 0.0;
    _coordinates = track.routeGeometry ?? [];

    _lastKnownPos = null;

    _currentWaypointIndex = 0;

    _stopwatch.reset();

    _state = SessionState.preview;

    notifyListeners();
  }

  bool startSession(LatLng userPos){
    const double startToleranceMeters = 20.0;

    if (_state != SessionState.preview || _coordinates.isEmpty){return false;}

    var startPointDistance = Geolocator.distanceBetween(
        userPos.latitude,
        userPos.longitude,
        _coordinates.first.latitude,
        _coordinates.first.longitude
    );

    if(startPointDistance > startToleranceMeters ){return false;}

    _stopwatch.start();
    _state = SessionState.active;


    notifyListeners();

    return true;
  }

  bool pauseSession(){

    if(_state == SessionState.active){
      _stopwatch.stop();
      _state = SessionState.paused;

      notifyListeners();
      return true;

    }
    else{
      return false;
    }
  }

  bool resumeSession(){
    if(_state == SessionState.paused){
      _stopwatch.start();
      _state = SessionState.active;

      notifyListeners();
      return true;
    }
    else{
      return false;
    }
  }

  bool cancelSession() {
    if(_state != SessionState.idle){
      _stopwatch.reset();
      _distanceCovered = 0.0;
      _currentWaypointIndex = 0;

      _lastKnownPos = null;

      _coordinates.clear();

      _state = SessionState.idle;

      notifyListeners();

      return true;
    }
    else{return false;}
  }

  void updatePosition(LatLng newPos){

    if(_state != SessionState.active){return;}

    const double distanceTolerence = 12.0;


    final lastKnownPos = _lastKnownPos;
    if(lastKnownPos != null){
      _distanceCovered += Geolocator.distanceBetween(lastKnownPos.latitude, lastKnownPos.longitude,newPos.latitude, newPos.longitude);
    }

    _lastKnownPos = newPos;




    var coords = _coordinates[_currentWaypointIndex];

    var distancePos = Geolocator.distanceBetween(coords.latitude, coords.longitude, newPos.latitude, newPos.longitude);

    if(distancePos < distanceTolerence){
      if(_currentWaypointIndex > 0) {
        var oldCoords = _coordinates[_currentWaypointIndex - 1];
        var distance = Geolocator.distanceBetween(
            oldCoords.latitude, oldCoords.longitude, coords.latitude,
            coords.longitude);

        _distanceRemaining -= distance;
      }

      _currentWaypointIndex++;

    }

    if(_currentWaypointIndex >= _coordinates.length){
      _stopwatch.stop();
      _state = SessionState.completed;
      notifyListeners();
      return;

    }

    notifyListeners();

    return;


  }


}
