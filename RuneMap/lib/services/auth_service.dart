import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'api_service.dart';

/// Service d'authentification gérant l'inscription, la connexion JWT,
/// la persistance sécurisée des identifiants et la reconnexion automatique.
class AuthService {
  static String get _baseUrl => ApiService.baseUrl;

  static const _storage = FlutterSecureStorage();
  static const String _tokenKey = 'jwt_access_token';
  static const String _userId = 'user_id';
  static const String _emailKey = 'user_email';
  static const String _passwordKey = 'user_password';


  /// Inscription d'un nouvel utilisateur
  static Future<void> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      }),
    );

    if (response.statusCode == 201) {
      return;
    } else if (response.statusCode == 409) {
      final body = jsonDecode(response.body);
      throw HttpException(body['detail'] ?? 'Identifiants déjà utilisés.');
    } else {
      throw HttpException('Erreur lors de la création du compte (${response.statusCode}).');
    }
  }

  /// Connexion et sauvegarde automatique du token JWT
  static Future<void> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email.trim().toLowerCase(),
        'password': password,
      }),
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> data = jsonDecode(response.body);

      final token = data['access_token'] as String?;
      if (token == null) {
        throw const HttpException('Réponse du serveur invalide (token manquant).');
      }

      await _storage.write(key: _tokenKey, value: token);
      await _storage.write(key: _emailKey, value: email.trim().toLowerCase());
      await _storage.write(key: _passwordKey, value: password);

      // Extraction robuste du userId (accepte int ou String)
      final rawUserId = data['id'];
      if (rawUserId != null) {
        await _storage.write(key: _userId, value: rawUserId.toString());
      }
    } else if (response.statusCode == 401) {
      throw const HttpException('Email ou mot de passe incorrect.');
    } else {
      throw HttpException('Échec de la connexion (${response.statusCode}).');
    }
  }

  Future<bool> isConnected() async {
    final token = await _storage.read(key: _tokenKey);
    return token != null;
  }

  Future<String?> getUserId() async {
    return await _storage.read(key: _userId);
  }

  /// Récupération du token pour les requêtes autorisées
  static Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  /// Tente une reconnexion automatique silencieuse avec les identifiants stockés sécuritairement
  static Future<bool> tryAutoReconnect() async {
    try {
      final email = await _storage.read(key: _emailKey);
      final password = await _storage.read(key: _passwordKey);
      if (email == null || password == null) return false;

      final response = await http.post(
        Uri.parse('$_baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final token = data['access_token'] as String?;
        if (token != null) {
          await _storage.write(key: _tokenKey, value: token);
          final rawUserId = data['id'];
          if (rawUserId != null) {
            await _storage.write(key: _userId, value: rawUserId.toString());
          }
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint("Échec de la reconnexion automatique : $e");
      return false;
    }
  }

  /// Déconnexion
  static Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userId);
    await _setupLogout();
  }

  static Future<void> _setupLogout() async {
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _passwordKey);
  }
}
