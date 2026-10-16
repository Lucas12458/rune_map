import 'dart:convert';
import 'package:pacmap/models/point_of_interest.dart';
import 'package:pacmap/models/track.dart';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = 'https://pac-map.onrender.com';

  Future<List<Track>> getTracks() async{
    final url = Uri.parse('$baseUrl/tracks');
    final response = await http.get(url);

    if (response.statusCode == 200) {
      final List<dynamic> rawList = jsonDecode(response.body);

      // On transforme chaque Map en instance de Track
      final List<Track> tracks = rawList
          .map((item) => Track.fromJson(item as Map<String, dynamic>))
          .toList();

      return tracks;
    } else {
      throw Exception('Erreur lors du chargement: ${response.statusCode}');
    }


  }

  Future<List<PointOfInterest>> getNearbyPois(double longitude,double latitude,double radiusMeters) async {
    final url = Uri.parse(
      '$baseUrl/pois/nearby?longitude=$longitude&latitude=$latitude&radius_meters=$radiusMeters',
    );

    final response = await http.get(url);

    if (response.statusCode == 200) {
      final List<dynamic> rawList = jsonDecode(response.body);

      // On transforme chaque Map en instance de Track
      final List<PointOfInterest> pois = rawList
          .map((item) => PointOfInterest.fromJson(item as Map<String, dynamic>))
          .toList();

      return pois;
    } else {
      throw Exception('Erreur lors du chargement: ${response.statusCode}');
    }
  }



}