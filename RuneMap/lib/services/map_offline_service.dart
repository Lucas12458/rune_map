import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:runemap/utils/geo_utils.dart';

/// Service gérant le téléchargement, le stockage en cache et la suppression
/// des régions de cartes géographiques pour une utilisation en mode hors-ligne.
class MapOfflineService {


  Future<bool> downloadTrackRegion (String trackId,String trackName, List<LatLng>bounds,String styleUrl,
      void Function(double progress)? onProgress)
  async {

    if(bounds.isEmpty){return false;}

    if (await isTrackDownloaded(trackId)) { return true; }

    LatLngBounds latLngBounds = GeoUtils.calculateBounds(bounds);

    double minZoom = 14.0;
    double maxZoom = 16.0;

    OfflineRegionDefinition offlineDef = OfflineRegionDefinition(bounds: latLngBounds,
        mapStyleUrl: styleUrl,
        minZoom: minZoom,
        maxZoom: maxZoom);

    var region = {
      "track_id" : trackId,
      "track_name" : trackName,
      "downloaded_at" : DateTime.now().toIso8601String()
    };


    Completer<bool> completer = Completer();

    try{
      await downloadOfflineRegion(offlineDef,metadata: region,onEvent: (DownloadRegionStatus status) {
        if (status is InProgress) {
          final progress = status.requiredResourceCount > 0
              ? status.completedResourceCount / status.requiredResourceCount
              : 0.0;
          if(onProgress != null){
            onProgress(progress.clamp(0.0, 1.0));
            debugPrint('Progression cache : ${(progress * 100).toStringAsFixed(1)}%');
          }
        } else if (status is Success) {
          if(!completer.isCompleted){
            completer.complete(true);
          }
        } else if (status is Error) {
          if(!completer.isCompleted){
            completer.complete(false);
          }
        }
      },
      );

    }
    catch(e)
    {
      if (!completer.isCompleted) {
        completer.complete(false);
      }
    }

    return await completer.future;




  }

  Future<bool> isTrackDownloaded(String trackId) async {
    List<OfflineRegion> offlineRegion = await getListOfRegions();

    for (final region in offlineRegion){
      if(region.metadata['track_id'] == trackId){
        return true;
      }

    }
    return false;
  }


  Future<bool> deleteTrackRegion(String trackId) async {
    List<OfflineRegion> offlineRegion = await getListOfRegions();

    for (final region in offlineRegion){
      if(region.metadata['track_id'] == trackId){
        deleteOfflineRegion(region.id);
      }

    }
    return false;
  }

  Future<bool> downloadMapRegion() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    double latitude = 45.64148679622499;
    double longitude = 5.869385986376887;

    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      try {
        try {
          Position? position = await Geolocator.getLastKnownPosition();
          position ??= await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 2),
            ),
          );
          latitude = position.latitude;
          longitude = position.longitude;
        } catch (e) {
          debugPrint("Utilisation des coordonnées par défaut pour le téléchargement hors-ligne.");
        }

        double radius = 2000.0;

        final bounds = GeoUtils.calculateBoundsFromCenter(latitude, longitude, radius);

        final points = [bounds.southwest, bounds.northeast];


        String mapId = 'user_location_cache';
        String styleUrl ='https://tiles.openfreemap.org/styles/liberty';

        if (await isTrackDownloaded(mapId)) {
          return true;
        }


        return await downloadTrackRegion(mapId, mapId, points,styleUrl,null);
      } catch (e) {
        debugPrint("Erreur lors du téléchargement de la région hors-ligne: $e");
        return false;
      }
    }
    else{return false;}
  }




}
