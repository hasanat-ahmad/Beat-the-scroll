import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The session in progress, as saved on the phone.
class SavedActiveSession {
  const SavedActiveSession({
    required this.id,
    required this.planned,
    required this.banked,
    required this.startedAt,
    required this.paused,
  });

  final String id;
  final Duration planned;

  /// Running time up to the last pause (or the last save while running).
  final Duration banked;
  final DateTime startedAt;
  final bool paused;

  Map<String, Object> toJson() => {
        'id': id,
        'plannedSeconds': planned.inSeconds,
        'bankedSeconds': banked.inSeconds,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'paused': paused,
      };

  static SavedActiveSession? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'];
    final planned = json['plannedSeconds'];
    final banked = json['bankedSeconds'];
    final started = DateTime.tryParse('${json['startedAt']}');
    final paused = json['paused'];
    if (id is! String || planned is! int || banked is! int ||
        started == null || paused is! bool) {
      return null;
    }
    return SavedActiveSession(
      id: id,
      planned: Duration(seconds: planned),
      banked: Duration(seconds: banked),
      startedAt: started,
      paused: paused,
    );
  }
}

/// Keeps the session in progress on the phone, so a restart can restore a
/// paused session (or cancel an interrupted one) without a connection.
abstract interface class ActiveSessionStore {
  Future<SavedActiveSession?> load(String uid);
  Future<void> save(String uid, SavedActiveSession session);
  Future<void> clear(String uid);
}

class PrefsActiveSessionStore implements ActiveSessionStore {
  const PrefsActiveSessionStore();

  static String _key(String uid) => 'active_session_v1_$uid';

  @override
  Future<SavedActiveSession?> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(uid));
    if (raw == null) return null;
    try {
      return SavedActiveSession.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(String uid, SavedActiveSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(uid), jsonEncode(session.toJson()));
  }

  @override
  Future<void> clear(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(uid));
  }
}

/// In memory, for tests.
class MemoryActiveSessionStore implements ActiveSessionStore {
  final Map<String, SavedActiveSession> sessions = {};

  @override
  Future<SavedActiveSession?> load(String uid) async => sessions[uid];

  @override
  Future<void> save(String uid, SavedActiveSession session) async =>
      sessions[uid] = session;

  @override
  Future<void> clear(String uid) async => sessions.remove(uid);
}
