


import 'package:latlong2/latlong.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

class MapOfflineService {


  Future<bool> dowloadTrackRegion (String trackId, List<LatLng>coordinates,double pixelRation,
      void Function(double progress)? onProgress)
  async {

    if(coordinates.isEmpty){return false;}

    if(await isTrackDownloaded(trackId)){return false;}




  }

  LatLngBounds _

  Future<bool> isTrackDownloaded(String trackId) async {}





}