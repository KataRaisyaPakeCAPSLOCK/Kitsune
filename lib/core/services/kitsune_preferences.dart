import 'package:flutter/foundation.dart';

import '../../features/auth/data/auth_service.dart';

@immutable
class ScheduleReminder {
  const ScheduleReminder({
    required this.key,
    required this.title,
    required this.time,
    required this.date,
    required this.episode,
    this.animeId,
    this.poster,
  });

  final String key;
  final String title;
  final String time;
  final String date;
  final int episode;
  final String? animeId;
  final String? poster;

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'time': time,
        'date': date,
        'episode': episode,
        if (animeId != null) 'animeId': animeId,
        if (poster != null) 'poster': poster,
      };

  factory ScheduleReminder.fromJson(Map<String, dynamic> json) =>
      ScheduleReminder(
        key: (json['key'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        time: (json['time'] ?? '').toString(),
        date: (json['date'] ?? '').toString(),
        episode: int.tryParse('${json['episode'] ?? ''}') ?? 0,
        animeId: json['animeId']?.toString(),
        poster: json['poster']?.toString(),
      );
}

/// Persisted user preferences, liked anime IDs, and schedule reminders.
///
/// Backed by [KitsuneAuth.savePreferences] when available so settings survive
/// across sessions in Supabase, while still working in-memory in tests.
class KitsunePreferences extends ChangeNotifier {
  KitsunePreferences({KitsuneAuth? auth}) : _auth = auth {
    if (auth != null) {
      loadFromMap(auth.preferences);
    }
  }

  final KitsuneAuth? _auth;

  String _quality = 'Otomatis';
  String _subtitleLanguage = 'Indonesia';
  String _audioLanguage = 'Jepang';
  bool _animeNotifications = true;
  bool _newEpisodeNotifications = true;
  bool _downloadWifiOnly = true;
  bool _accountPrivate = false;
  Set<String> _likedIds = {};
  List<ScheduleReminder> _reminders = [];

  String get quality => _quality;
  String get subtitleLanguage => _subtitleLanguage;
  String get audioLanguage => _audioLanguage;
  bool get animeNotifications => _animeNotifications;
  bool get newEpisodeNotifications => _newEpisodeNotifications;
  bool get downloadWifiOnly => _downloadWifiOnly;
  bool get accountPrivate => _accountPrivate;
  Set<String> get likedIds => Set.unmodifiable(_likedIds);
  List<ScheduleReminder> get reminders => List.unmodifiable(_reminders);

  void syncFromAuth() {
    final auth = _auth;
    if (auth == null) return;
    loadFromMap(auth.preferences);
  }

  void loadFromMap(Map<String, dynamic> raw) {
    if (raw.isEmpty) return;
    _quality = _string(raw['quality']) ?? _quality;
    _subtitleLanguage = _string(raw['subtitleLanguage']) ?? _subtitleLanguage;
    _audioLanguage = _string(raw['audioLanguage']) ?? _audioLanguage;
    _animeNotifications =
        _bool(raw['animeNotifications']) ?? _animeNotifications;
    _newEpisodeNotifications =
        _bool(raw['newEpisodeNotifications']) ?? _newEpisodeNotifications;
    _downloadWifiOnly = _bool(raw['downloadWifiOnly']) ?? _downloadWifiOnly;
    _accountPrivate = _bool(raw['accountPrivate']) ?? _accountPrivate;
    final rawLikes = raw['likedIds'];
    if (rawLikes is List) {
      _likedIds =
          rawLikes.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet();
    }
    final rawReminders = raw['reminders'];
    if (rawReminders is List) {
      _reminders = rawReminders
          .whereType<Map>()
          .map((e) => ScheduleReminder.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.key.isNotEmpty && e.title.isNotEmpty)
          .toList();
    }
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'quality': _quality,
        'subtitleLanguage': _subtitleLanguage,
        'audioLanguage': _audioLanguage,
        'animeNotifications': _animeNotifications,
        'newEpisodeNotifications': _newEpisodeNotifications,
        'downloadWifiOnly': _downloadWifiOnly,
        'accountPrivate': _accountPrivate,
        'likedIds': _likedIds.toList(growable: false),
        'reminders': _reminders.map((r) => r.toJson()).toList(growable: false),
      };

  Future<void> setQuality(String value) async {
    if (_quality == value) return;
    _quality = value;
    await _commit();
  }

  Future<void> setSubtitleLanguage(String value) async {
    if (_subtitleLanguage == value) return;
    _subtitleLanguage = value;
    await _commit();
  }

  Future<void> setAudioLanguage(String value) async {
    if (_audioLanguage == value) return;
    _audioLanguage = value;
    await _commit();
  }

  Future<void> setAnimeNotifications(bool value) async {
    if (_animeNotifications == value) return;
    _animeNotifications = value;
    await _commit();
  }

  Future<void> setNewEpisodeNotifications(bool value) async {
    if (_newEpisodeNotifications == value) return;
    _newEpisodeNotifications = value;
    await _commit();
  }

  Future<void> setDownloadWifiOnly(bool value) async {
    if (_downloadWifiOnly == value) return;
    _downloadWifiOnly = value;
    await _commit();
  }

  Future<void> setAccountPrivate(bool value) async {
    if (_accountPrivate == value) return;
    _accountPrivate = value;
    await _commit();
  }

  bool isLiked(String animeId) => _likedIds.contains(animeId);

  Future<bool> toggleLike(String animeId) async {
    if (animeId.isEmpty) return false;
    final next = Set<String>.from(_likedIds);
    final added = next.add(animeId);
    if (!added) next.remove(animeId);
    _likedIds = next;
    await _commit();
    return added;
  }

  bool hasReminder(String key) => _reminders.any((item) => item.key == key);

  Future<bool> toggleReminder(ScheduleReminder reminder) async {
    final index = _reminders.indexWhere((item) => item.key == reminder.key);
    final next = List<ScheduleReminder>.from(_reminders);
    bool added;
    if (index >= 0) {
      next.removeAt(index);
      added = false;
    } else {
      next.insert(0, reminder);
      added = true;
    }
    _reminders = next;
    await _commit();
    return added;
  }

  Future<void> removeReminder(String key) async {
    final next = _reminders.where((item) => item.key != key).toList();
    if (next.length == _reminders.length) return;
    _reminders = next;
    await _commit();
  }

  Future<void> clearReminders() async {
    if (_reminders.isEmpty) return;
    _reminders = [];
    await _commit();
  }

  Future<void> _commit() async {
    notifyListeners();
    final auth = _auth;
    if (auth == null) return;
    try {
      await auth.savePreferences(toJson());
    } catch (_) {
      // Best-effort persistence; local state remains updated for the session.
    }
  }

  static String? _string(dynamic value) {
    final text = value?.toString();
    return text == null || text.isEmpty ? null : text;
  }

  static bool? _bool(dynamic value) => value is bool ? value : null;
}
