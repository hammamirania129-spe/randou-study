import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:5038/api',
  );

  static const Duration timeout = Duration(seconds: 15);

  // TOKEN JWT
  static Future<String> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    if (token == null || token.isEmpty) {
      throw Exception('Utilisateur non connecté.');
    }

    return token;
  }

  // REQUETES HTTP
  static Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (authenticated) {
      final token = await _getToken();
      headers['Authorization'] = 'Bearer $token';
    }

    final uri = Uri.parse('$baseUrl/$path');

    late http.Response response;

    switch (method) {
      case 'GET':
        response = await http.get(uri, headers: headers).timeout(timeout);
        break;

      case 'POST':
        response = await http
            .post(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(timeout);
        break;

      case 'PUT':
        response = await http
            .put(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(timeout);
        break;

      case 'DELETE':
        response = await http
            .delete(
              uri,
              headers: headers,
              body: body == null ? null : jsonEncode(body),
            )
            .timeout(timeout);
        break;

      default:
        throw Exception('Méthode HTTP invalide.');
    }

    return _handleResponse(response);
  }

  static Map<String, dynamic> _map(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw Exception('Réponse serveur invalide.');
  }

  static List<Map<String, dynamic>> _list(dynamic data) {
    if (data is List) {
      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    }

    throw Exception('Liste serveur invalide.');
  }

  // INSCRIPTION
  static Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password, {
    String firstName = '',
    String lastName = '',
    String country = 'Tunisie',
  }) async {
    return _map(
      await _request(
        'POST',
        'auth/register',
        authenticated: false,
        body: {
          'username': name.trim(),
          'firstName': firstName.trim(),
          'lastName': lastName.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'country': country.trim(),
        },
      ),
    );
  }

  // CONNEXION
  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    return _map(
      await _request(
        'POST',
        'auth/login',
        authenticated: false,
        body: {'email': email.trim().toLowerCase(), 'password': password},
      ),
    );
  }

  static Future<Map<String, dynamic>> me() async {
    return _map(await _request('GET', 'auth/me'));
  }

  // DECONNEXION
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('auth_token');
    await prefs.remove('active_user');
  }

  // TIMER SERVEUR
  static Future<Map<String, dynamic>> startSession(
    String subject,
    String mode, {
    int? targetMinutes,
  }) async {
    return _map(
      await _request(
        'POST',
        'sessions/start',
        body: {
          'subject': subject.trim(),
          'mode': mode,
          'targetMinutes': ?targetMinutes,
        },
      ),
    );
  }

  // RECUPERATION DU TIMER ACTIF
  static Future<Map<String, dynamic>> getActiveSession() async {
    return _map(await _request('GET', 'sessions/active'));
  }

  // PAUSE
  static Future<Map<String, dynamic>> pauseSession() async {
    return _map(await _request('POST', 'sessions/pause'));
  }

  // REPRISE
  static Future<Map<String, dynamic>> resumeSession() async {
    return _map(await _request('POST', 'sessions/resume'));
  }

  // ARRET ET SAUVEGARDE
  static Future<Map<String, dynamic>> stopSession() async {
    return _map(await _request('POST', 'sessions/stop'));
  }
// SYNCHRONISATION DES EVENEMENTS
static Future<Map<String, dynamic>> syncSessionEvent(
  Map<String, dynamic> event,
) async {
  return _map(
    await _request(
      'POST',
      'sessions/sync',
      body: event,
    ),
  );
}
  // ANCIENNE METHODE - COMPATIBILITE TEMPORAIRE
  static Future<Map<String, dynamic>> addSession(
    String subject,
    int durationMinutes,
  ) async {
    throw Exception('Utilisez le nouveau timer sécurisé.');
  }

  // HISTORIQUE
  static Future<List<Map<String, dynamic>>> getSessions() async {
    return _list(await _request('GET', 'sessions/history'));
  }

  // STATISTIQUES
  static Future<Map<String, dynamic>> getDashboard() async {
    return _map(await _request('GET', 'statistics/dashboard'));
  }

  // CREATION CHALLENGE
  static Future<Map<String, dynamic>> addChallenge(
    String title,
    int targetMinutes, {
    String type = 'TimeGoal',
    bool isCollective = false,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? registrationDeadline,
    int requiredDays = 7,
    int dailyMinimumMinutes = 30,
    String timeZoneId = 'Africa/Tunis',
  }) async {
    return _map(
      await _request(
        'POST',
        'challenges',
        body: {
          'title': title.trim(),
          'targetMinutes': targetMinutes,
          'type': type,
          'isCollective': isCollective,
          'requiredDays': requiredDays,
          'dailyMinimumMinutes': dailyMinimumMinutes,
          'timeZoneId': timeZoneId,

          if (startDate != null)
            'startDate': startDate.toUtc().toIso8601String(),

          if (endDate != null) 'endDate': endDate.toUtc().toIso8601String(),

          if (registrationDeadline != null)
            'registrationDeadline': registrationDeadline
                .toUtc()
                .toIso8601String(),
        },
      ),
    );
  }

  // LISTE DES CHALLENGES
  static Future<List<Map<String, dynamic>>> getChallenges() async {
    return _list(await _request('GET', 'challenges'));
  }

  // REJOINDRE PAR ID
  static Future<Map<String, dynamic>> joinChallenge(int challengeId) async {
    return _map(await _request('POST', 'challenges/$challengeId/join'));
  }

  // REJOINDRE PAR CODE
  static Future<Map<String, dynamic>> joinChallengeByCode(String code) async {
    return _map(
      await _request(
        'POST',
        'challenges/join/${Uri.encodeComponent(code.trim())}',
      ),
    );
  }

  // CLASSEMENT D'UN CHALLENGE
  static Future<List<Map<String, dynamic>>> getChallengeRanking(
    int challengeId,
  ) async {
    return _list(await _request('GET', 'challenges/$challengeId/ranking'));
  }

  // INVITER UN UTILISATEUR
  static Future<Map<String, dynamic>> inviteUser(
    int challengeId,
    String email,
  ) async {
    return _map(
      await _request(
        'POST',
        'challenges/$challengeId/invite',
        body: {'email': email.trim().toLowerCase()},
      ),
    );
  }

  // LISTE DES INVITATIONS
  static Future<List<Map<String, dynamic>>> getInvitations() async {
    return _list(await _request('GET', 'challenges/invitations'));
  }

  // ACCEPTER OU REFUSER UNE INVITATION
  static Future<Map<String, dynamic>> respondInvitation(
    int invitationId,
    bool accept,
  ) async {
    return _map(
      await _request(
        'POST',
        'challenges/invitations/$invitationId/respond',
        body: {'accept': accept},
      ),
    );
  }

  // PROFIL
  static Future<Map<String, dynamic>> getProfile() async {
    return _map(await _request('GET', 'users/profile'));
  }

  // MODIFIER LE PROFIL
  static Future<Map<String, dynamic>> updateProfile(
    String username,
    String country, {
    String? firstName,
    String? lastName,
    int? dailyGoalMinutes,
    String? language,
    String? theme,
    bool? notificationsEnabled,
    bool? isProfilePublic,
    bool? isStatisticsPublic,
    bool? isActivityPublic,
  }) async {
    return _map(
      await _request(
        'PUT',
        'users/profile',
        body: {
          'username': username.trim(),
          'country': country.trim(),

          if (firstName != null) 'firstName': firstName.trim(),

          if (lastName != null) 'lastName': lastName.trim(),

          'dailyGoalMinutes': ?dailyGoalMinutes,

          'language': ?language,

          'theme': ?theme,

          'notificationsEnabled': ?notificationsEnabled,

          'isProfilePublic': ?isProfilePublic,

          'isStatisticsPublic': ?isStatisticsPublic,

          'isActivityPublic': ?isActivityPublic,
        },
      ),
    );
  }

  // PHOTO DE PROFIL
  static Future<Map<String, dynamic>> uploadProfilePhoto(
    List<int> bytes,
    String filename,
  ) async {
    final token = await _getToken();

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/users/profile/photo'),
    );

    request.headers['Authorization'] = 'Bearer $token';

    request.files.add(
      http.MultipartFile.fromBytes('photo', bytes, filename: filename),
    );

    final streamed = await request.send().timeout(timeout);

    final response = await http.Response.fromStream(streamed).timeout(timeout);

    return _map(_handleResponse(response));
  }

  // RECUPERER LA PHOTO
  static Future<List<int>?> getProfilePhoto() async {
    final token = await _getToken();

    final response = await http
        .get(
          Uri.parse('$baseUrl/users/profile/photo'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(timeout);

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }

    _handleResponse(response);

    return null;
  }

  // SUPPRIMER LA PHOTO
  static Future<void> deleteProfilePhoto() async {
    await _request('DELETE', 'users/profile/photo');
  }

  // SUPPRIMER LE COMPTE
  static Future<void> deleteAccount(String password) async {
    await _request('DELETE', 'users/profile', body: {'password': password});

    await logout();
  }

  // CLASSEMENTS
  static Future<List<Map<String, dynamic>>> getLeaderboard({
    String period = 'general',
  }) async {
    String path = 'leaderboard';

    if (period == 'weekly') {
      path = 'leaderboard/weekly';
    } else if (period == 'monthly') {
      path = 'leaderboard/monthly';
    }

    return _list(await _request('GET', path));
  }

  // NOTIFICATIONS
  static Future<List<Map<String, dynamic>>> getNotifications() async {
    return _list(await _request('GET', 'notifications'));
  }

  // MARQUER COMME LUE
  static Future<void> markNotificationRead(int notificationId) async {
    await _request('PUT', 'notifications/$notificationId/read');
  }

  // MARQUER TOUT COMME LU
  static Future<void> markAllNotificationsRead() async {
    await _request('PUT', 'notifications/read-all');
  }

  // GESTION DES ERREURS
  static dynamic _handleResponse(http.Response response) {
    final success = response.statusCode >= 200 && response.statusCode < 300;

    if (response.statusCode == 401) {
      throw Exception('Session expirée ou identifiants incorrects.');
    }

    if (response.statusCode == 403) {
      throw Exception('Vous ne disposez pas des autorisations nécessaires.');
    }

    if (response.body.isEmpty) {
      if (success) {
        return <String, dynamic>{};
      }

      throw Exception('Erreur serveur (${response.statusCode}).');
    }

    final raw = utf8.decode(response.bodyBytes);

    dynamic data;

    try {
      data = jsonDecode(raw);
    } on FormatException {
      data = raw;
    }

    if (success) {
      return data;
    }

    if (data is Map) {
      final errors = data['errors'];

      if (errors is Map && errors.isNotEmpty) {
        final messages = errors.values
            .expand((value) => value is List ? value : [value])
            .join('\n');

        throw Exception(messages);
      }

      throw Exception(
        data['message'] ??
            data['title'] ??
            'Erreur serveur (${response.statusCode}).',
      );
    }

    throw Exception(
      data is String ? data : 'Erreur serveur (${response.statusCode}).',
    );
  }
}
