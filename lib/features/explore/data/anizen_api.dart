import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Exception thrown when the Anizen API cannot satisfy a request.
class AnizenException implements Exception {
  const AnizenException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

const _imageOrigin = 'https://api.anizen.tr';

String? _normalizeImageUrl(dynamic value) {
  final text = AnimeItem._nonEmpty(value);
  if (text == null) return null;
  if (text.startsWith('//')) return 'https:$text';
  final uri = Uri.tryParse(text);
  if (uri == null) return text;
  if (uri.host == 'aniapi.anizen.tr') {
    return uri.replace(host: 'api.anizen.tr').toString();
  }
  if (!uri.hasScheme) {
    return text.startsWith('/') ? '$_imageOrigin$text' : '$_imageOrigin/$text';
  }
  return text;
}

class AnimeItem {
  const AnimeItem({
    required this.id,
    required this.title,
    this.poster,
    this.type,
    this.subCount,
    this.dubCount,
    this.isAdult = false,
    this.description,
    this.score,
    this.genres = const [],
    this.episodeCount,
    this.releaseDate,
    this.duration,
    this.status,
    this.rating,
  });

  final String id;
  final String title;
  final String? poster;
  final String? type;
  final String? subCount;
  final String? dubCount;
  final bool isAdult;
  final String? description;
  final String? score;
  final List<String> genres;
  final String? episodeCount;
  final String? releaseDate;
  final String? duration;
  final String? status;
  final String? rating;

  factory AnimeItem.fromJson(Map<String, dynamic> json) {
    final info = _asMap(json['animeInfo']) ?? const {};
    final tv = _asMap(json['tvInfo']) ?? _asMap(info['tvInfo']) ?? const {};
    final rawGenres = info['Genres'] ?? json['genres'];
    final title = (json['title'] ?? '').toString();
    final rating =
        (info['Rating'] ?? tv['rating'] ?? json['rating'] ?? '').toString();
    final genres = rawGenres is List
        ? rawGenres.map((genre) => genre.toString()).toList(growable: false)
        : const <String>[];
    final flaggedAdult = json['adultContent'] == true ||
        json['adultContent'] == 1 ||
        rating.toLowerCase().contains('rx') ||
        rating.toLowerCase().contains('r+') ||
        title.toLowerCase().contains('uncensored') ||
        title.toLowerCase().contains('hentai') ||
        genres.any((genre) => genre.toLowerCase() == 'hentai');
    return AnimeItem(
      id: (json['id'] ?? json['slug'] ?? '').toString(),
      title: title,
      poster: _normalizeImageUrl(json['poster']),
      isAdult: flaggedAdult,
      type: _nonEmpty(json['showType'] ?? tv['showType'] ?? json['type']),
      subCount: _nonEmpty(json['sub_count'] ?? tv['sub'] ?? json['subCount']),
      dubCount: _nonEmpty(json['dub_count'] ?? tv['dub'] ?? json['dubCount']),
      description: _nonEmpty(json['description'] ?? info['Overview']),
      score: _nonEmpty(info['MAL Score'] ?? json['score']),
      genres: genres,
      episodeCount: _nonEmpty(
          tv['eps'] ?? tv['sub'] ?? json['episodeCount'] ?? json['eps']),
      releaseDate:
          _nonEmpty(tv['releaseDate'] ?? json['releaseDate'] ?? info['Aired']),
      duration:
          _nonEmpty(tv['duration'] ?? json['duration'] ?? info['Duration']),
      status: _nonEmpty(json['status'] ?? info['Status']),
      rating: _nonEmpty(tv['rating'] ?? info['Rating'] ?? json['rating']),
    );
  }

  static String? _nonEmpty(dynamic value) {
    final text = value?.toString();
    return text == null || text.isEmpty || text == 'null' ? null : text;
  }

  static Map<String, dynamic>? _asMap(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : null;
}

class StreamServer {
  const StreamServer({
    required this.name,
    required this.embed,
    this.id,
  });

  final String name;
  final String embed;
  final String? id;

  factory StreamServer.fromJson(Map<String, dynamic> json) => StreamServer(
        name: (json['server_name'] ?? json['name'] ?? 'Server').toString(),
        embed: (json['embed'] ?? json['file'] ?? '').toString(),
        id: json['server_id']?.toString(),
      );
}

class AnimeEpisode {
  const AnimeEpisode({
    required this.episodeNumber,
    required this.id,
    this.title,
    this.jname,
    this.hasSub = false,
    this.hasDub = false,
    this.filler = false,
    this.malId,
    this.streams = const {},
  });

  final int episodeNumber;
  final String id;
  final String? title;
  final String? jname;
  final bool hasSub;
  final bool hasDub;
  final bool filler;
  final String? malId;

  /// Stream servers grouped by type (`sub`, `hsub`, `dub`, ...).
  final Map<String, List<StreamServer>> streams;

  factory AnimeEpisode.fromJson(Map<String, dynamic> json) {
    final rawStreams = AnimeItem._asMap(json['streams']) ?? const {};
    final streams = <String, List<StreamServer>>{};
    rawStreams.forEach((key, value) {
      if (value is! List) return;
      final servers = value
          .whereType<Map>()
          .map((item) => StreamServer.fromJson(Map<String, dynamic>.from(item)))
          .where((server) => server.embed.isNotEmpty)
          .toList(growable: false);
      if (servers.isNotEmpty) streams[key] = servers;
    });
    return AnimeEpisode(
      episodeNumber: int.tryParse('${json['episode_no'] ?? ''}') ?? 0,
      id: (json['id'] ?? '').toString(),
      title: AnimeItem._nonEmpty(json['title']),
      jname: AnimeItem._nonEmpty(json['jname']),
      hasSub: json['hasSub'] == true || streams.containsKey('sub'),
      hasDub: json['hasDub'] == true || streams.containsKey('dub'),
      filler: json['filler'] == true,
      malId: AnimeItem._nonEmpty(json['malId']),
      streams: streams,
    );
  }

  bool get hasStreams => streams.values.any((servers) => servers.isNotEmpty);

  List<String> get streamTypes => streams.keys.toList(growable: false);

  String get displayTitle {
    final value = title?.trim();
    if (value == null || value.isEmpty) return 'Episode $episodeNumber';
    return value;
  }

  /// A normalized label for the stream type (hsub is shown as sub).
  static String typeLabel(String type) => switch (type.toLowerCase()) {
        'hsub' => 'Sub',
        'sub' => 'Sub',
        'dub' => 'Dub',
        _ => type.toUpperCase(),
      };
}

class AnimeSeason {
  const AnimeSeason({
    required this.id,
    required this.title,
    this.season,
    this.poster,
    this.order = 0,
  });

  final String id;
  final String title;
  final String? season;
  final String? poster;
  final int order;

  factory AnimeSeason.fromJson(Map<String, dynamic> json) => AnimeSeason(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        season: AnimeItem._nonEmpty(json['season']),
        poster: _normalizeImageUrl(json['season_poster']),
        order: int.tryParse('${json['data_number'] ?? ''}') ?? 0,
      );
}

class AnimeDetail {
  const AnimeDetail({
    required this.anime,
    required this.episodes,
    this.synopsis,
    this.totalEpisodes = 0,
    this.studios = const [],
    this.producers = const [],
    this.recommended = const [],
    this.seasons = const [],
    this.japaneseTitle,
    this.aired,
    this.premiered,
    this.rating,
    this.status,
    this.duration,
  });

  final AnimeItem anime;
  final List<AnimeEpisode> episodes;
  final String? synopsis;
  final int totalEpisodes;
  final List<String> studios;
  final List<String> producers;
  final List<AnimeItem> recommended;
  final List<AnimeSeason> seasons;
  final String? japaneseTitle;
  final String? aired;
  final String? premiered;
  final String? rating;
  final String? status;
  final String? duration;

  bool get isAdult => anime.isAdult;

  factory AnimeDetail.fromJson(Map<String, dynamic> json) {
    final data = AnimeItem._asMap(json['data']) ?? json;
    final info = AnimeItem._asMap(data['animeInfo']) ?? const {};
    final infoTv = AnimeItem._asMap(info['tvInfo']);
    final episodeInfo = AnimeItem._asMap(data['episodes']) ?? const {};
    final rawEpisodes = episodeInfo['episodes'];
    final episodes = rawEpisodes is List
        ? rawEpisodes
            .whereType<Map>()
            .map((item) =>
                AnimeEpisode.fromJson(Map<String, dynamic>.from(item)))
            .where((episode) => episode.episodeNumber > 0)
            .toList()
        : <AnimeEpisode>[];
    episodes.sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));

    final recommended = <AnimeItem>[];
    final rawRecommended = data['recommended_data'];
    if (rawRecommended is List) {
      for (final item in rawRecommended.whereType<Map>()) {
        final anime = AnimeItem.fromJson(Map<String, dynamic>.from(item));
        if (anime.id.isNotEmpty && anime.title.isNotEmpty && !anime.isAdult) {
          recommended.add(anime);
        }
      }
    }

    final seasons = <AnimeSeason>[];
    final rawSeasons = json['seasons'];
    if (rawSeasons is List) {
      for (final item in rawSeasons.whereType<Map>()) {
        final season = AnimeSeason.fromJson(Map<String, dynamic>.from(item));
        if (season.id.isNotEmpty) seasons.add(season);
      }
      seasons.sort((a, b) => a.order.compareTo(b.order));
    }

    return AnimeDetail(
      anime: AnimeItem.fromJson(data),
      episodes: episodes,
      synopsis: AnimeItem._nonEmpty(info['Overview'] ?? data['description']),
      totalEpisodes: int.tryParse('${episodeInfo['totalEpisodes'] ?? ''}') ??
          episodes.length,
      studios: _stringList(info['Studios']),
      producers: _stringList(info['Producers']),
      recommended: recommended,
      seasons: seasons,
      japaneseTitle: AnimeItem._nonEmpty(info['Japanese'] ?? data['jname']),
      aired: AnimeItem._nonEmpty(info['Aired']),
      premiered: AnimeItem._nonEmpty(info['Premiered']),
      rating: AnimeItem._nonEmpty(infoTv?['rating'] ?? info['Rating']),
      status: AnimeItem._nonEmpty(info['Status']),
      duration: AnimeItem._nonEmpty(info['Duration']),
    );
  }

  static List<String> _stringList(dynamic value) => value is List
      ? value.map((item) => item.toString()).toList(growable: false)
      : const [];
}

class AnimeScheduleItem {
  const AnimeScheduleItem({
    required this.title,
    required this.time,
    required this.episode,
    this.id,
    this.date,
    this.poster,
    this.isAdult = false,
  });

  final String title;
  final String time;
  final int episode;
  final String? id;
  final String? date;
  final String? poster;
  final bool isAdult;

  factory AnimeScheduleItem.fromJson(Map<String, dynamic> json) =>
      AnimeScheduleItem(
        title: (json['title'] ?? '').toString(),
        time: (json['time'] ?? '').toString(),
        episode: int.tryParse((json['episode_no'] ?? '').toString()) ?? 0,
        id: AnimeItem._nonEmpty(json['id']),
        date: AnimeItem._nonEmpty(json['releaseDate']),
        poster: _normalizeImageUrl(json['poster']),
        isAdult: json['adultContent'] == true || json['adultContent'] == 1,
      );
}

class AnimeSearchSuggestion {
  const AnimeSearchSuggestion({
    required this.id,
    required this.title,
    this.poster,
    this.type,
    this.duration,
  });

  final String id;
  final String title;
  final String? poster;
  final String? type;
  final String? duration;

  factory AnimeSearchSuggestion.fromJson(Map<String, dynamic> json) =>
      AnimeSearchSuggestion(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        poster: _normalizeImageUrl(json['poster']),
        type: AnimeItem._nonEmpty(json['showType']),
        duration: AnimeItem._nonEmpty(json['duration']),
      );
}

class AnizenHomeData {
  const AnizenHomeData({
    required this.spotlights,
    required this.trending,
    required this.popular,
    this.genres = const [],
  });

  final List<AnimeItem> spotlights;
  final List<AnimeItem> trending;
  final List<AnimeItem> popular;
  final List<String> genres;
}

class AnizenApi {
  AnizenApi({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        baseUrl = _normalizeBaseUrl(baseUrl ?? defaultBaseUrl);

  static const defaultBaseUrl = String.fromEnvironment(
    'ANIZEN_API_BASE_URL',
    defaultValue: 'https://api.anizen.tr',
  );

  final http.Client _client;
  final String baseUrl;

  static String _normalizeBaseUrl(String value) {
    var normalized = value.trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized.isEmpty ? defaultBaseUrl : normalized;
  }

  Future<AnizenHomeData> home() async {
    final results = await _getResults('/api/home');
    if (results is! Map) throw const AnizenException('Missing home data');
    List<AnimeItem> section(dynamic value) => value is List
        ? value
            .whereType<Map>()
            .map((item) => AnimeItem.fromJson(Map<String, dynamic>.from(item)))
            .where((item) =>
                item.id.isNotEmpty && item.title.isNotEmpty && !item.isAdult)
            .toList(growable: false)
        : const [];
    final rawGenres = results['genres'];
    return AnizenHomeData(
      spotlights: section(results['spotlights']),
      trending: section(results['trending']),
      popular: section(results['mostPopular']),
      genres: rawGenres is List
          ? rawGenres.map((genre) => genre.toString()).toList(growable: false)
          : const [],
    );
  }

  Future<AnimeDetail> info(String id) async {
    if (id.trim().isEmpty) {
      throw const AnizenException('ID anime tidak valid.');
    }
    final results = await _getResults('/api/info', {'id': id});
    final map = results is Map ? Map<String, dynamic>.from(results) : null;
    if (map == null || map['data'] is! Map) {
      throw const AnizenException('Detail anime tidak ditemukan.');
    }
    final detail = AnimeDetail.fromJson(map);
    if (detail.anime.id.isEmpty || detail.anime.title.isEmpty) {
      throw const AnizenException('Detail anime tidak lengkap.');
    }
    return detail;
  }

  Future<List<AnimeScheduleItem>> schedule({String? date}) async {
    final results = await _getResults(
        '/api/schedule', date == null ? null : {'date': date});
    final list = results is List
        ? results
        : results is Map && results['schedule'] is List
            ? results['schedule'] as List
            : null;
    if (list == null) {
      throw const AnizenException('Missing schedule data');
    }
    return list
        .whereType<Map>()
        .map((item) =>
            AnimeScheduleItem.fromJson(Map<String, dynamic>.from(item)))
        .where((item) =>
            item.title.isNotEmpty && item.time.isNotEmpty && !item.isAdult)
        .toList(growable: false);
  }

  Future<List<AnimeItem>> search(String keyword, {int page = 1}) =>
      _list('/api/search', {'keyword': keyword, 'page': '$page'});

  Future<List<AnimeItem>> category(String category, {int page = 1}) =>
      _list('/api/$category', {'page': '$page'});

  Future<List<AnimeItem>> catalog({int page = 1}) =>
      _list('/api/catalog', {'page': '$page'});

  Future<List<AnimeItem>> filter({
    String? keyword,
    String? type,
    String? status,
    List<String> genres = const [],
    String? season,
    String? sort,
    int page = 1,
  }) {
    final query = <String, String>{'page': '$page'};
    if (keyword != null && keyword.trim().isNotEmpty) {
      query['keyword'] = keyword.trim();
    }
    if (type != null && type.isNotEmpty) query['type'] = type;
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (genres.isNotEmpty) query['genres'] = genres.join(',');
    if (season != null && season.isNotEmpty) query['season'] = season;
    if (sort != null && sort.isNotEmpty) query['sort'] = sort;
    return _list('/api/filter', query);
  }

  Future<List<AnimeSearchSuggestion>> suggestions(String keyword) async {
    if (keyword.trim().isEmpty) return const [];
    final results =
        await _getResults('/api/search/suggest', {'keyword': keyword.trim()});
    if (results is! List) return const [];
    return results
        .whereType<Map>()
        .map((item) =>
            AnimeSearchSuggestion.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => item.id.isNotEmpty && item.title.isNotEmpty)
        .toList(growable: false);
  }

  Future<List<AnimeItem>> topSearch() async {
    final results = await _getResults('/api/top-search');
    if (results is! List) return const [];
    return results
        .whereType<Map>()
        .map((item) => AnimeItem.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => item.id.isNotEmpty && item.title.isNotEmpty)
        .toList(growable: false);
  }

  Future<AnimeItem?> random() async {
    final results = await _getResults('/api/random');
    final map = results is Map && results['data'] is Map
        ? Map<String, dynamic>.from(results['data'] as Map)
        : results is Map
            ? Map<String, dynamic>.from(results)
            : null;
    if (map == null) return null;
    final item = AnimeItem.fromJson(map);
    return item.id.isEmpty || item.isAdult ? null : item;
  }

  Future<StreamServer?> stream(
    String animeId,
    int episodeNumber, {
    String type = 'sub',
  }) async {
    final results = await _getResults('/api/stream', {
      'id': '$animeId?ep=$episodeNumber',
      'type': type,
    });
    if (results is! Map) return null;
    final streamingLink = AnimeItem._asMap(results['streamingLink']);
    final link =
        streamingLink == null ? null : AnimeItem._asMap(streamingLink['link']);
    final file = (link?['file'] ?? '').toString();
    if (file.isEmpty) return null;
    return StreamServer(
      name: (streamingLink?['server'] ?? 'Server').toString(),
      embed: file,
      id: streamingLink?['id']?.toString(),
    );
  }

  Future<Map<String, dynamic>> meta() async {
    final results = await _getResults('/api/meta');
    return results is Map ? Map<String, dynamic>.from(results) : const {};
  }

  @visibleForTesting
  static List<AnimeItem> decodeListResponse(String responseBody) {
    final body = jsonDecode(responseBody);
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw const FormatException('Unexpected API response');
    }
    final results = body['results'];
    final data = results is List
        ? results
        : results is Map
            ? results['data']
            : null;
    if (data is! List) throw const FormatException('Missing anime list');
    return data
        .whereType<Map>()
        .map((item) => AnimeItem.fromJson(Map<String, dynamic>.from(item)))
        .where((item) =>
            item.id.isNotEmpty && item.title.isNotEmpty && !item.isAdult)
        .toList(growable: false);
  }

  Future<List<AnimeItem>> _list(String path, Map<String, String> query) async {
    final results = await _getResults(path, query);
    final data = results is List
        ? results
        : results is Map
            ? results['data']
            : null;
    if (data is! List) throw const AnizenException('Missing anime list');
    return data
        .whereType<Map>()
        .map((item) => AnimeItem.fromJson(Map<String, dynamic>.from(item)))
        .where((item) =>
            item.id.isNotEmpty && item.title.isNotEmpty && !item.isAdult)
        .toList(growable: false);
  }

  Future<dynamic> _getResults(
    String path, [
    Map<String, String>? query,
  ]) async {
    final uri = _uri(path, query);
    try {
      final response =
          await _client.get(uri).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw AnizenException(
          'API Anizen mengembalikan status ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map) {
        throw const AnizenException('Respons API tidak valid.');
      }
      if (body['success'] != true) {
        throw AnizenException(
          (body['message'] ?? 'Permintaan ke Anizen gagal.').toString(),
        );
      }
      return body['results'];
    } on TimeoutException {
      throw const AnizenException('Koneksi ke Anizen timeout. Coba lagi.');
    } on FormatException {
      throw const AnizenException('Respons API tidak dapat dibaca.');
    }
  }

  Uri _uri(String path, Map<String, String>? query) {
    final base = Uri.parse(baseUrl);
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final resolved = base.resolve(normalizedPath);
    if (query == null || query.isEmpty) return resolved;
    return resolved.replace(queryParameters: query);
  }

  void close() => _client.close();
}
