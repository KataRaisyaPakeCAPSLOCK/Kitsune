import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../explore/data/anizen_api.dart';

/// Error from the favorites / history backend with a safe UI message.
class LibraryException implements Exception {
  const LibraryException(this.message);

  final String message;

  @override
  String toString() => message;
}

@immutable
class FavoriteAnime {
  const FavoriteAnime({
    required this.animeId,
    required this.title,
    this.poster,
    this.type,
    this.score,
    this.genres = const [],
    this.createdAt,
  });

  final String animeId;
  final String title;
  final String? poster;
  final String? type;
  final String? score;
  final List<String> genres;
  final DateTime? createdAt;

  factory FavoriteAnime.fromRow(Map<String, dynamic> row) => FavoriteAnime(
        animeId: (row['anime_id'] ?? '').toString(),
        title: (row['title'] ?? '').toString(),
        poster: _poster(row['poster']),
        type: _text(row['type']),
        score: _text(row['score']),
        genres: _genres(row['genres']),
        createdAt: DateTime.tryParse('${row['created_at'] ?? ''}'),
      );

  AnimeItem toAnimeItem() => AnimeItem(
        id: animeId,
        title: title,
        poster: poster,
        type: type,
        score: score,
        genres: genres,
      );

  static String? _text(dynamic value) {
    final text = value?.toString();
    return text == null || text.isEmpty || text == 'null' ? null : text;
  }

  static String? _poster(dynamic value) => _text(value)
      ?.replaceFirst('https://aniapi.anizen.tr/', 'https://api.anizen.tr/');

  static List<String> _genres(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList(growable: false);
    }
    return const [];
  }
}

@immutable
class WatchHistoryItem {
  const WatchHistoryItem({
    required this.animeId,
    required this.title,
    required this.episodeNumber,
    required this.watchedAt,
    this.poster,
    this.type,
    this.episodeTitle,
  });

  final String animeId;
  final String title;
  final int episodeNumber;
  final DateTime watchedAt;
  final String? poster;
  final String? type;
  final String? episodeTitle;

  factory WatchHistoryItem.fromRow(Map<String, dynamic> row) =>
      WatchHistoryItem(
        animeId: (row['anime_id'] ?? '').toString(),
        title: (row['title'] ?? '').toString(),
        episodeNumber: int.tryParse('${row['episode_number'] ?? ''}') ?? 1,
        watchedAt: DateTime.tryParse('${row['watched_at'] ?? ''}')?.toLocal() ??
            DateTime.now(),
        poster: FavoriteAnime._poster(row['poster']),
        type: FavoriteAnime._text(row['type']),
        episodeTitle: FavoriteAnime._text(row['episode_title']),
      );

  AnimeItem toAnimeItem() => AnimeItem(
        id: animeId,
        title: title,
        poster: poster,
        type: type,
      );

  String get subtitle {
    final episode = 'Episode $episodeNumber';
    final name = episodeTitle?.trim();
    return name == null || name.isEmpty ? episode : '$episode • $name';
  }
}

abstract class LibraryRepository {
  bool get isRemote;

  Future<List<FavoriteAnime>> loadFavorites();

  Future<bool> isFavorite(String animeId);

  Future<void> addFavorite(AnimeItem anime);

  Future<void> removeFavorite(String animeId);

  Future<List<WatchHistoryItem>> loadHistory();

  Future<void> recordWatch({
    required AnimeItem anime,
    required int episodeNumber,
    String? episodeTitle,
  });

  Future<void> removeHistory(String animeId);

  Future<void> clearHistory();
}

/// In-memory backend used while Supabase is not configured or in tests.
class DemoLibraryRepository implements LibraryRepository {
  DemoLibraryRepository({bool seedHistory = true}) {
    if (seedHistory) _seedHistory();
  }

  final Map<String, FavoriteAnime> _favorites = {};
  final Map<String, WatchHistoryItem> _history = {};

  @override
  bool get isRemote => false;

  @override
  Future<List<FavoriteAnime>> loadFavorites() async {
    final items = _favorites.values.toList()
      ..sort((a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return items;
  }

  @override
  Future<bool> isFavorite(String animeId) async =>
      _favorites.containsKey(animeId);

  @override
  Future<void> addFavorite(AnimeItem anime) async {
    _favorites[anime.id] = FavoriteAnime(
      animeId: anime.id,
      title: anime.title,
      poster: anime.poster,
      type: anime.type,
      score: anime.score,
      genres: anime.genres,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<void> removeFavorite(String animeId) async {
    _favorites.remove(animeId);
  }

  @override
  Future<List<WatchHistoryItem>> loadHistory() async {
    final items = _history.values.toList()
      ..sort((a, b) => b.watchedAt.compareTo(a.watchedAt));
    return items;
  }

  @override
  Future<void> recordWatch({
    required AnimeItem anime,
    required int episodeNumber,
    String? episodeTitle,
  }) async {
    _history[anime.id] = WatchHistoryItem(
      animeId: anime.id,
      title: anime.title,
      poster: anime.poster,
      type: anime.type,
      episodeNumber: episodeNumber,
      episodeTitle: episodeTitle,
      watchedAt: DateTime.now(),
    );
  }

  @override
  Future<void> removeHistory(String animeId) async {
    _history.remove(animeId);
  }

  @override
  Future<void> clearHistory() async {
    _history.clear();
  }

  void _seedHistory() {
    final now = DateTime.now();
    final seeds = [
      ('Moonlit Blade', 12, '18 menit tersisa', now),
      ('Neon Ronin', 7, '9 menit tersisa', now),
      ('Kitsune no Yume', 5, 'Selesai', now.subtract(const Duration(days: 1))),
      (
        'Tidal Hearts',
        3,
        '21 menit tersisa',
        now.subtract(const Duration(days: 1))
      ),
      (
        'Sakura Protocol',
        9,
        '4 menit tersisa',
        now.subtract(const Duration(days: 1))
      ),
    ];
    for (final seed in seeds) {
      final item = WatchHistoryItem(
        animeId: seed.$1.toLowerCase().replaceAll(' ', '-'),
        title: seed.$1,
        episodeNumber: seed.$2,
        episodeTitle: seed.$3,
        watchedAt: seed.$4,
      );
      _history[item.animeId] = item;
    }
  }
}

/// Supabase-backed favorites and watch history protected by row level
/// security. The current auth session supplies the user id.
class SupabaseLibraryRepository implements LibraryRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  bool get isRemote => true;

  String? get _userId => _client.auth.currentUser?.id;

  String _requireUserId() {
    final id = _userId;
    if (id == null) {
      throw const LibraryException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }
    return id;
  }

  @override
  Future<List<FavoriteAnime>> loadFavorites() async {
    final id = _userId;
    if (id == null) return const [];
    final rows = await _client
        .from('favorites')
        .select()
        .eq('user_id', id)
        .order('created_at', ascending: false);
    return rows
        .whereType<Map>()
        .map((row) => FavoriteAnime.fromRow(Map<String, dynamic>.from(row)))
        .where((item) => item.animeId.isNotEmpty && item.title.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<bool> isFavorite(String animeId) async {
    final id = _userId;
    if (id == null) return false;
    final row = await _client
        .from('favorites')
        .select('anime_id')
        .eq('user_id', id)
        .eq('anime_id', animeId)
        .maybeSingle();
    return row != null;
  }

  @override
  Future<void> addFavorite(AnimeItem anime) async {
    final id = _requireUserId();
    await _client.from('favorites').upsert({
      'user_id': id,
      'anime_id': anime.id,
      'title': anime.title,
      'poster': anime.poster,
      'type': anime.type,
      'score': anime.score,
      'genres': anime.genres,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,anime_id');
  }

  @override
  Future<void> removeFavorite(String animeId) async {
    final id = _userId;
    if (id == null) return;
    await _client
        .from('favorites')
        .delete()
        .eq('user_id', id)
        .eq('anime_id', animeId);
  }

  @override
  Future<List<WatchHistoryItem>> loadHistory() async {
    final id = _userId;
    if (id == null) return const [];
    final rows = await _client
        .from('watch_history')
        .select()
        .eq('user_id', id)
        .order('watched_at', ascending: false);
    return rows
        .whereType<Map>()
        .map((row) => WatchHistoryItem.fromRow(Map<String, dynamic>.from(row)))
        .where((item) => item.animeId.isNotEmpty && item.title.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> recordWatch({
    required AnimeItem anime,
    required int episodeNumber,
    String? episodeTitle,
  }) async {
    final id = _requireUserId();
    await _client.from('watch_history').upsert({
      'user_id': id,
      'anime_id': anime.id,
      'title': anime.title,
      'poster': anime.poster,
      'type': anime.type,
      'episode_number': episodeNumber,
      'episode_title': episodeTitle,
      'watched_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,anime_id');
  }

  @override
  Future<void> removeHistory(String animeId) async {
    final id = _userId;
    if (id == null) return;
    await _client
        .from('watch_history')
        .delete()
        .eq('user_id', id)
        .eq('anime_id', animeId);
  }

  @override
  Future<void> clearHistory() async {
    final id = _userId;
    if (id == null) return;
    await _client.from('watch_history').delete().eq('user_id', id);
  }
}
