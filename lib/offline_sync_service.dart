import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineSyncService {
  static const String _queueKey = 'lollistudy_pending_events';
  static const String _metaKey = 'lollistudy_session_meta';

  static final Connectivity _connectivity = Connectivity();

  static Future<Map<String, dynamic>> Function(Map<String, dynamic>)? _sender;

  static StreamSubscription<List<ConnectivityResult>>? _subscription;
  static bool _isSyncing = false;

  static String generateClientSessionId() => _generateUuid();

  static String _generateUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));

    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  static Future<void> initialize({
    required Future<Map<String, dynamic>> Function(Map<String, dynamic>)
    sendEvent,
  }) async {
    _sender = sendEvent;

    await _subscription?.cancel();

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        syncPending();
      }
    });

    await syncPending();
  }

  static Map<String, dynamic> _readMeta(SharedPreferences prefs) {
    final raw = prefs.getString(_metaKey);

    if (raw == null) return {};

    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  static Future<void> enqueue({
    required String clientSessionId,
    required String action,
    required DateTime occurredAt,
    required int expectedRevision,
    int? activeStudySessionId,
    String? subject,
    String mode = 'Focus',
    int? targetMinutes,
  }) async {
    const allowed = ['start', 'pause', 'resume', 'stop'];

    if (!allowed.contains(action)) {
      throw ArgumentError('Action invalide: $action');
    }

    if (clientSessionId.isEmpty) {
      throw ArgumentError('ClientSessionId obligatoire.');
    }

    final prefs = await SharedPreferences.getInstance();
    final events = _readEvents(prefs);
    final metadata = _readMeta(prefs);

    final savedMeta = metadata[clientSessionId];

    if (savedMeta is Map && action != 'start') {
      activeStudySessionId = savedMeta['id'] ?? activeStudySessionId;

      expectedRevision = savedMeta['revision'] ?? expectedRevision;
    }

    final event = <String, dynamic>{
      'eventId': _generateUuid(),
      'clientSessionId': clientSessionId,
      'activeStudySessionId': activeStudySessionId,
      'action': action,
      'occurredAt': occurredAt.toUtc().toIso8601String(),
      'expectedRevision': expectedRevision,
    };

    if (action == 'start') {
      if (subject == null || subject.trim().isEmpty) {
        throw ArgumentError('Matière obligatoire.');
      }

      event['subject'] = subject.trim();
      event['mode'] = mode;
      event['targetMinutes'] = targetMinutes;
    }

    events.add(event);

    await prefs.setString(_queueKey, jsonEncode(events));

    await syncPending();
  }

  static List<Map<String, dynamic>> _readEvents(SharedPreferences prefs) {
    final raw = prefs.getString(_queueKey);

    if (raw == null || raw.isEmpty) return [];

    final decoded = jsonDecode(raw) as List;

    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<void> syncPending() async {
    if (_isSyncing || _sender == null) return;

    _isSyncing = true;

    try {
      final connectivity = await _connectivity.checkConnectivity();

      if (!connectivity.any((r) => r != ConnectivityResult.none)) {
        return;
      }

      final prefs = await SharedPreferences.getInstance();

      while (true) {
        final events = _readEvents(prefs);

        if (events.isEmpty) break;

        final current = events.first;

        try {
          final response = await _sender!(current);

          final sessionId = response['id'];
          final revision = response['revision'];
          final clientId = current['clientSessionId'].toString();

          events.removeAt(0);

          if (current['action'] == 'stop') {
            final metadata = _readMeta(prefs);
            metadata.remove(clientId);

            await prefs.setString(_metaKey, jsonEncode(metadata));
          } else if (sessionId != null || revision != null) {
            final metadata = _readMeta(prefs);

            metadata[clientId] = {'id': sessionId, 'revision': revision};

            await prefs.setString(_metaKey, jsonEncode(metadata));

            for (final event in events) {
              if (event['clientSessionId'] == clientId) {
                if (sessionId != null) {
                  event['activeStudySessionId'] = sessionId;
                }

                if (revision != null) {
                  event['expectedRevision'] = revision;
                }
              }
            }
          }

          await prefs.setString(_queueKey, jsonEncode(events));
        } catch (e) {
          debugPrint('Offline Sync: $e');
          break;
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  static Future<int> pendingCount() async {
    final prefs = await SharedPreferences.getInstance();
    return _readEvents(prefs).length;
  }

  static Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    _sender = null;
  }
}
