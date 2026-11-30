import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';


/// Service surveillant l'activation et le statut du service GPS / localisation de l'appareil.
class LocationStatusService extends ChangeNotifier{
  StreamSubscription<ServiceStatus>? _subscription;

  bool _isGpsEnabled = false;


  bool get isGpsEnabled => _isGpsEnabled;


  void init() async{
    _isGpsEnabled = await Geolocator.isLocationServiceEnabled();
    notifyListeners();


    _subscription = Geolocator.getServiceStatusStream().listen((ServiceStatus status){
        final bool newStatus = status == ServiceStatus.enabled;

        if(newStatus != _isGpsEnabled){
          _isGpsEnabled = newStatus;
          notifyListeners();
        }
      });
  }



  @override
  void dispose(){
    _subscription?.cancel();
    super.dispose();
  }

}