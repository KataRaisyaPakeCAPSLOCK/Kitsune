import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CommentException implements Exception {
  const CommentException(this.message);

  final String message;

  @override
  String toString() => message;
}

@immutable
class AnimeComment {
  const AnimeComment({
    required this.id,
    required this.animeId,
    required this.userId,
    required this.username,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String animeId;
  final String userId;
  final String username;
  final String body;
  final DateTime createdAt;

  factory AnimeComment.fromRow(Map<String, dynamic> row) => AnimeComment(
        id: (row['id'] ?? '').toString(),
        animeId: (row['anime_id'] ?? '').toString(),
        userId: (row['user_id'] ?? '').toString(),
        username: (row['username'] ?? 'Pengguna Kitsune').toString(),
        body: (row['body'] ?? '').toString(),
        createdAt: DateTime.tryParse('${row['created_at'] ?? ''}')?.toLocal() ??
            DateTime.now(),
      );
}

abstract class CommentRepository {
  bool get isRemote;

  Future<List<AnimeComment>> loadComments(String animeId);

  Future<AnimeComment> addComment({
    required String animeId,
    required String body,
    required String username,
    String? userId,
  });

  Future<void> deleteComment(String commentId);
}

/// In-memory comment store used in tests and when Supabase is not wired.
class DemoCommentRepository implements CommentRepository {
  final Map<String, List<AnimeComment>> _store = {};
  int _nextId = 1;

  @override
  bool get isRemote => false;

  @override
  Future<List<AnimeComment>> loadComments(String animeId) async =>
      List.unmodifiable(_store[animeId] ?? const []);

  @override
  Future<AnimeComment> addComment({
    required String animeId,
    required String body,
    required String username,
    String? userId,
  }) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      throw const CommentException('Komentar tidak boleh kosong.');
    }
    if (trimmed.length > 500) {
      throw const CommentException('Komentar maksimal 500 karakter.');
    }
    final comment = AnimeComment(
      id: 'demo-comment-${_nextId++}',
      animeId: animeId,
      userId: userId ?? 'demo-user',
      username: username.trim().isEmpty ? 'Pengguna Kitsune' : username.trim(),
      body: trimmed,
      createdAt: DateTime.now(),
    );
    final list = _store.putIfAbsent(animeId, () => []);
    list.insert(0, comment);
    return comment;
  }

  @override
  Future<void> deleteComment(String commentId) async {
    for (final list in _store.values) {
      list.removeWhere((item) => item.id == commentId);
    }
  }
}

/// Supabase-backed anime comments protected by row level security.
class SupabaseCommentRepository implements CommentRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  bool get isRemote => true;

  String? get _userId => _client.auth.currentUser?.id;

  String _requireUserId() {
    final id = _userId;
    if (id == null) {
      throw const CommentException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }
    return id;
  }

  @override
  Future<List<AnimeComment>> loadComments(String animeId) async {
    if (animeId.trim().isEmpty) return const [];
    try {
      final rows = await _client
          .from('anime_comments')
          .select()
          .eq('anime_id', animeId)
          .order('created_at', ascending: false);
      return rows
          .whereType<Map>()
          .map((row) => AnimeComment.fromRow(Map<String, dynamic>.from(row)))
          .where((item) => item.id.isNotEmpty && item.body.isNotEmpty)
          .toList(growable: false);
    } on PostgrestException catch (error) {
      throw CommentException(_messageFor(error));
    } catch (_) {
      throw const CommentException(
        'Gagal memuat komentar. Periksa koneksi internet.',
      );
    }
  }

  @override
  Future<AnimeComment> addComment({
    required String animeId,
    required String body,
    required String username,
    String? userId,
  }) async {
    final id = _requireUserId();
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      throw const CommentException('Komentar tidak boleh kosong.');
    }
    if (trimmed.length > 500) {
      throw const CommentException('Komentar maksimal 500 karakter.');
    }
    final author =
        username.trim().isEmpty ? 'Pengguna Kitsune' : username.trim();
    try {
      final row = await _client
          .from('anime_comments')
          .insert({
            'anime_id': animeId,
            'user_id': id,
            'username': author,
            'body': trimmed,
          })
          .select()
          .single();
      return AnimeComment.fromRow(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      throw CommentException(_messageFor(error));
    } catch (_) {
      throw const CommentException(
        'Gagal mengirim komentar. Periksa koneksi internet.',
      );
    }
  }

  @override
  Future<void> deleteComment(String commentId) async {
    final id = _requireUserId();
    try {
      await _client
          .from('anime_comments')
          .delete()
          .eq('id', commentId)
          .eq('user_id', id);
    } on PostgrestException catch (error) {
      throw CommentException(_messageFor(error));
    } catch (_) {
      throw const CommentException(
        'Gagal menghapus komentar. Periksa koneksi internet.',
      );
    }
  }

  String _messageFor(PostgrestException error) {
    final message = error.message.toLowerCase();
    if (error.code == '42P01' || message.contains('anime_comments')) {
      return 'Tabel komentar belum dibuat di Supabase. Jalankan migrasi 0002_comments.sql.';
    }
    return 'Gagal memproses komentar. ${error.message}';
  }
}
