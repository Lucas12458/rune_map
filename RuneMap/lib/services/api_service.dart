import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/point_of_interest.dart';
import '../models/track.dart';
import 'auth_service.dart';

/// Service gérant les communications HTTP avec l'API distante.
/// Charge l'URL de base depuis le fichier env.json à la racine de manière synchrone.
class ApiService {
  static final String baseUrl = _loadBaseUrl();

  static String _loadBaseUrl() {
    // Priorité aux variables injectées via --dart-define ou --dart-define-from-file=env.json
    const apiUrl = String.fromEnvironment('API_BASE_URL');
    if (apiUrl.isNotEmpty) return apiUrl;

    const baseUrlEnv = String.fromEnvironment('base_url');
    if (baseUrlEnv.isNotEmpty) return baseUrlEnv;

    return 'https://pac-map.onrender.com';
  }

  static const _storage = FlutterSecureStorage();
  static const String _tokenKey = 'jwt_access_token';

  // --- Helpers headers & token ---

  Future<Map<String, String>> _headers({bool needsAuth = false}) async {
    final headers = {'Content-Type': 'application/json'};
    if (needsAuth) {
      final token = await _storage.read(key: _tokenKey);
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  /// Wrapper pour exécuter une requête authentifiée avec reconnexion automatique en cas de 401 (token expiré)
  Future<http.Response> _sendWithAuthRetry(Future<http.Response> Function(Map<String, String> headers) requestFn) async {
    Map<String, String> headers = await _headers(needsAuth: true);
    http.Response response = await requestFn(headers);

    if (response.statusCode == 401) {
      debugPrint("Token expiré (401). Tentative de reconnexion automatique via AuthService...");
      final success = await AuthService.tryAutoReconnect();
      if (success) {
        debugPrint("Reconnexion automatique réussie. Nouvelle tentative de la requête...");
        headers = await _headers(needsAuth: true);
        response = await requestFn(headers);
      } else {
        debugPrint("Échec de la reconnexion automatique. Déconnexion.");
        await AuthService.logout();
      }
    }
    return response;
  }

  // --- Authentification ---

  Future<void> register(String username, String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: await _headers(),
      body: jsonEncode({
        'username': username.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      }),
    );

    if (response.statusCode != 201) {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Erreur inscription: ${response.statusCode}');
    }
  }

  Future<void> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: await _headers(),
      body: jsonEncode({
        'email': email.trim().toLowerCase(),
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body);
      await _storage.write(key: _tokenKey, value: body['access_token'] as String);
    } else {
      throw Exception('Identifiants invalides (${response.statusCode})');
    }
  }

  Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
  }

  Future<bool> isAuthenticated() async {
    final token = await _storage.read(key: _tokenKey);
    return token != null && token.isNotEmpty;
  }

  // --- Profil Utilisateur (/user/me) ---

  Future<Map<String, dynamic>?> getMyProfile() async {
    final response = await _sendWithAuthRetry((headers) => http.get(
      Uri.parse('$baseUrl/users/me'),
      headers: headers,
    ));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
  }

  /// Synchronise l'XP et le niveau accumulés en local
  Future<bool> updateMyProfile({int? xp, int? level, String? username}) async {
    final body = <String, dynamic>{};
    if (xp != null) body['xp'] = xp;
    if (level != null) body['level'] = level;
    if (username != null) body['username'] = username;

    if (body.isEmpty) return false;

    final response = await _sendWithAuthRetry((headers) => http.patch(
      Uri.parse('$baseUrl/users/me'),
      headers: headers,
      body: jsonEncode(body),
    ));

    return response.statusCode == 200;
  }

  // --- Tracks & POIs existants ---

  List<Track> _parseTracks(String responseBody) {
    final List<dynamic> rawList = jsonDecode(responseBody) as List<dynamic>;
    return rawList
        .map((item) => Track.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static const String _cacheKey = 'cached_tracks_json';
  static const String _fallbackAssetPath = 'assets/data/default_tracks.json';

  Future<List<Track>> getTracks() async {
    final prefs = await SharedPreferences.getInstance();

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/tracks'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // Sauvegarde la réponse brute valide en cache local
        await prefs.setString(_cacheKey, response.body);
        return _parseTracks(response.body);
      }
    } catch (_) {
      // Erreur réseau, serveur éteint ou timeout : passage au fallback
    }

    // 1er repli : dernier résultat valide mis en cache
    final cachedBody = prefs.getString(_cacheKey);
    if (cachedBody != null && cachedBody.isNotEmpty) {
      return _parseTracks(cachedBody);
    }

    // 2e repli garanti : parcours embarqués dans l'application
    final fallbackBody = await rootBundle.loadString(_fallbackAssetPath);
    return _parseTracks(fallbackBody);
  }

  Future<List<PointOfInterest>> getNearbyPois(double longitude, double latitude, double radiusMeters) async {
    final url = Uri.parse(
      '$baseUrl/pois/nearby?longitude=$longitude&latitude=$latitude&radius_meters=$radiusMeters',
    );
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final List<dynamic> rawList = jsonDecode(response.body);
      return rawList.map((item) => PointOfInterest.fromJson(item as Map<String, dynamic>)).toList();
    }
    throw Exception('Erreur lors du chargement des POIs: ${response.statusCode}');
  }

  /// Récupère les POIs associés à un parcours précis
  Future<List<PointOfInterest>> getPoisForTrack(int trackId) async {
    final response = await http.get(Uri.parse('$baseUrl/track-pois/track/$trackId'));
    if (response.statusCode == 200) {
      final List<dynamic> rawList = jsonDecode(response.body);
      return rawList.map((item) => PointOfInterest.fromJson(item as Map<String, dynamic>)).toList();
    }
    throw Exception('Erreur lors du chargement des POIs du parcours: ${response.statusCode}');
  }

  // --- Progression & Interactions de jeu ---

  /// Enregistre qu'un point d'intérêt a été collecté par le joueur
  Future<bool> collectPoi(int poiId,int userId) async {
    final response = await _sendWithAuthRetry((headers) => http.post(
      Uri.parse('$baseUrl/interactions/'),
      headers: headers,
      body: jsonEncode({'poi_id': poiId,'user_id': userId}),
    ));
    return response.statusCode == 200 || response.statusCode == 201;
  }

  Future<bool> startTrackProgression(int trackId, int userId) async {
    final response = await _sendWithAuthRetry((headers) => http.post(
      Uri.parse('$baseUrl/progressions/start'),
      headers: headers,
      body: jsonEncode({
        'user_id': userId,
        'track_id': trackId,
      }),
    ));
    return response.statusCode == 200 || response.statusCode == 201;
  }

  Future<bool> markTrackAsCompleted(int userId, int trackId) async {
    final response = await _sendWithAuthRetry((headers) => http.patch(
      Uri.parse('$baseUrl/progressions/complete?user_id=$userId&track_id=$trackId'),
      headers: headers,
    ));
    return response.statusCode == 200;
  }

  Future<bool> deleteTrackProgression(int userId, int trackId) async {
    final response = await _sendWithAuthRetry((headers) => http.delete(
      Uri.parse('$baseUrl/progressions?user_id=$userId&track_id=$trackId'),
      headers: headers,
    ));
    return response.statusCode == 204;
  }

  Future<List<dynamic>> listUserProgression(int userId, {bool? completedOnly}) async {
    final uri = Uri.parse('$baseUrl/progressions/user/$userId').replace(
      queryParameters: completedOnly != null ? {'completed_only': completedOnly.toString()} : null,
    );

    final response = await _sendWithAuthRetry((headers) => http.get(
      uri,
      headers: headers,
    ));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }
    throw Exception('Erreur lors du chargement des progressions: ${response.statusCode}');
  }

  // --- Statistiques ---

  Future<Map<String, dynamic>?> getMyStats() async {
    final response = await _sendWithAuthRetry((headers) => http.get(
      Uri.parse('$baseUrl/stats/me'),
      headers: headers,
    ));
    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is List && decoded.isNotEmpty && decoded.first is Map<String, dynamic>) {
        return decoded.first as Map<String, dynamic>;
      }
    }
    return null;
  }

  /// Synchronise les statistiques globales du joueur avec le serveur
  Future<Map<String, dynamic>?> syncMyStats({
    required int totalCompletedTracks,
    required double totalDistanceMeters,
    required int totalPelletsEaten,
    required int totalEnemiesKilled,
  }) async {
    final response = await _sendWithAuthRetry((headers) => http.post(
      Uri.parse('$baseUrl/stats/sync'),
      headers: headers,
      body: jsonEncode({
        'total_completed_tracks': totalCompletedTracks,
        'total_distance_meters': totalDistanceMeters,
        'total_pellets_eaten': totalPelletsEaten,
        'total_enemies_killed': totalEnemiesKilled,
      }),
    ));

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Erreur lors de la synchronisation des stats: ${response.statusCode}');
  }

  // --- Achievements ---

  Future<List<dynamic>> getMyAchievements() async {
    final response = await _sendWithAuthRetry((headers) => http.get(
      Uri.parse('$baseUrl/users/me/achievements'),
      headers: headers,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }
    throw Exception('Erreur lors du chargement des achievements: ${response.statusCode}');
  }

  Future<Map<String, dynamic>?> unlockMyAchievement(String achievementId, {DateTime? unlockedAt}) async {
    final body = <String, dynamic>{'achievement_id': achievementId};
    if (unlockedAt != null) {
      body['unlocked_at'] = unlockedAt.toIso8601String();
    }
    final response = await _sendWithAuthRetry((headers) => http.post(
      Uri.parse('$baseUrl/users/me/achievements'),
      headers: headers,
      body: jsonEncode(body),
    ));
    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
  }

  Future<List<dynamic>> bulkUnlockMyAchievements(List<Map<String, dynamic>> achievements) async {
    final response = await _sendWithAuthRetry((headers) => http.post(
      Uri.parse('$baseUrl/users/me/achievements/bulk'),
      headers: headers,
      body: jsonEncode({'achievements': achievements}),
    ));
    if (response.statusCode == 201) {
      return jsonDecode(response.body) as List<dynamic>;
    }
    throw Exception('Erreur lors du déblocage en masse des achievements: ${response.statusCode}');
  }

  Future<Map<String, dynamic>?> getMyAchievementIds() async {
    final response = await _sendWithAuthRetry((headers) => http.get(
      Uri.parse('$baseUrl/users/me/achievements/ids'),
      headers: headers,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
  }

  Future<List<String>> getMyUnlockedAchievementIds() async {
    final data = await getMyAchievementIds();
    if (data != null && data['unlocked_ids'] is List) {
      return List<String>.from(data['unlocked_ids']);
    }
    return [];
  }

  Future<Map<String, dynamic>?> getMyAchievement(String achievementId) async {
    final response = await _sendWithAuthRetry((headers) => http.get(
      Uri.parse('$baseUrl/users/me/achievements/$achievementId'),
      headers: headers,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
  }

  Future<bool> deleteMyAchievement(String achievementId) async {
    final response = await _sendWithAuthRetry((headers) => http.delete(
      Uri.parse('$baseUrl/users/me/achievements/$achievementId'),
      headers: headers,
    ));
    return response.statusCode == 204;
  }

  Future<Map<String, dynamic>?> checkMyAchievement(String achievementId) async {
    final response = await _sendWithAuthRetry((headers) => http.get(
      Uri.parse('$baseUrl/users/me/achievements/$achievementId/check'),
      headers: headers,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
  }

  Future<List<dynamic>> getUserAchievements(int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/users/$userId/achievements'),
      headers: await _headers(),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }
    throw Exception('Erreur lors du chargement des achievements de l\'utilisateur: ${response.statusCode}');
  }
}
