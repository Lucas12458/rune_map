import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';


/// Service surveillant l'état de la connectivité réseau de l'appareil en temps réel.
class ConnectivityService extends ChangeNotifier{
  StreamSubscription<List<ConnectivityResult>>? subscription;
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  void init() async{
    List<ConnectivityResult> connectivity = await Connectivity().checkConnectivity();

    if(connectivity.isNotEmpty && !connectivity.contains(ConnectivityResult.none)){
      _isConnected = true;
    }
    else{
      _isConnected = false;
    }

    notifyListeners();

    subscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> result) {
      final bool newStatus = result.isNotEmpty && !result.contains(ConnectivityResult.none);
        if (newStatus != _isConnected) {
          _isConnected = newStatus;
          notifyListeners();
        }
    });
  }


  @override
  void dispose(){
    super.dispose();
    subscription?.cancel();
  }



}