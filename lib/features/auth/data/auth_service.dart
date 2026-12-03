import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';

/// A signed-in Kitsune user.
@immutable
class KitsuneUser {
  const KitsuneUser({
    required this.id,
    required this.username,
    this.email,
    this.displayName,
    this.isPro = false,
    this.proUntil,
  });

  final String id;
  final String username;
  final String? email;

  /// Name shown on the profile. Falls back to [username].
  final String? displayName;

  /// Whether the account currently has an active Pro plan.
  final bool isPro;

  /// End of the Pro trial/subscription, when known.
  final DateTime? proUntil;

  String get name {
    final value = displayName?.trim();
    return value == null || value.isEmpty ? username : value;
  }

  KitsuneUser copyWith({
    String? displayName,
    bool? isPro,
    DateTime? proUntil,
    bool clearProUntil = false,
  }) =>
      KitsuneUser(
        id: id,
        username: username,
        email: email,
        displayName: displayName ?? this.displayName,
        isPro: isPro ?? this.isPro,
        proUntil: clearProUntil ? null : (proUntil ?? this.proUntil),
      );
}

/// Error with an Indonesian message that is safe to show in the UI.
class KitsuneAuthException implements Exception {
  const KitsuneAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class KitsuneAuth {
  /// Whether this implementation talks to a remote Supabase project.
  bool get isRemote;

  KitsuneUser? get currentUser;

  /// Restores a previous Supabase session on app start.
  Future<KitsuneUser?> restore();

  Future<KitsuneUser> signIn(String username, String password);

  Future<KitsuneUser> signUp(String username, String password);

  /// Starts (or ends) the Pro plan for the signed-in account.
  Future<KitsuneUser> setPlan({required bool pro, DateTime? until});

  /// Updates the display name without changing the login username.
  Future<KitsuneUser> updateDisplayName(String name);

  /// User preferences stored on the account (settings, likes, reminders).
  Map<String, dynamic> get preferences;

  /// Persists user preferences on the account.
  Future<void> savePreferences(Map<String, dynamic> data);

  Future<void> signOut();
}

/// Local fallback used until Supabase credentials are configured.
///
/// Accounts only live in memory for the current app session.
class DemoAuth implements KitsuneAuth {
  final Map<String, String> _accounts = {};
  final Map<String, DateTime?> _proUntil = {};
  final Map<String, String> _displayNames = {};
  final Map<String, Map<String, dynamic>> _preferences = {};
  KitsuneUser? _current;

  @override
  bool get isRemote => false;

  @override
  KitsuneUser? get currentUser => _current;

  @override
  Map<String, dynamic> get preferences {
    final key = _normalize(_current?.username ?? '');
    if (key.isEmpty) return const {};
    return Map<String, dynamic>.from(_preferences[key] ?? const {});
  }

  @override
  Future<void> savePreferences(Map<String, dynamic> data) async {
    final key = _normalize(_current?.username ?? '');
    if (key.isEmpty) return;
    _preferences[key] = Map<String, dynamic>.from(data);
  }

  @override
  Future<KitsuneUser?> restore() async => _current;

  @override
  Future<KitsuneUser> signIn(String username, String password) async {
    final key = _normalize(username);
    final stored = _accounts[key];
    if (stored == null) {
      throw const KitsuneAuthException(
        'Akun belum ada di sesi ini. Pilih "Buat akun" terlebih dahulu.',
      );
    }
    if (stored != password) {
      throw const KitsuneAuthException('Username atau password salah.');
    }
    final user = _userFor(key, username);
    _current = user;
    return user;
  }

  @override
  Future<KitsuneUser> signUp(String username, String password) async {
    final key = _normalize(username);
    if (_accounts.containsKey(key)) {
      throw const KitsuneAuthException('Username sudah dipakai.');
    }
    _accounts[key] = password;
    final user = _userFor(key, username);
    _current = user;
    return user;
  }

  @override
  Future<KitsuneUser> setPlan({required bool pro, DateTime? until}) async {
    final key = _normalize(_current?.username ?? '');
    if (key.isEmpty) {
      throw const KitsuneAuthException('Belum ada akun yang masuk.');
    }
    _proUntil[key] =
        pro ? (until ?? DateTime.now().add(const Duration(days: 7))) : null;
    final user = _userFor(key, _current!.username);
    _current = user;
    return user;
  }

  @override
  Future<KitsuneUser> updateDisplayName(String name) async {
    final key = _normalize(_current?.username ?? '');
    if (key.isEmpty) {
      throw const KitsuneAuthException('Belum ada akun yang masuk.');
    }
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) _displayNames[key] = trimmed;
    final user = _userFor(key, _current!.username);
    _current = user;
    return user;
  }

  @override
  Future<void> signOut() async {
    _current = null;
  }

  KitsuneUser _userFor(String key, String username) {
    final until = _proUntil[key];
    return KitsuneUser(
      id: 'demo-$key',
      username: username.trim(),
      displayName: _displayNames[key],
      isPro: until != null && until.isAfter(DateTime.now()),
      proUntil: until,
    );
  }

  String _normalize(String value) => value.trim().toLowerCase();
}

/// Supabase Auth implementation. Usernames are mapped to an internal email
/// such as `raisa@kitsune.app` because Supabase requires an email address.
class SupabaseAuth implements KitsuneAuth {
  KitsuneUser? _current;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  bool get isRemote => true;

  @override
  KitsuneUser? get currentUser {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    _current = _toKitsuneUser(user);
    return _current;
  }

  @override
  Future<KitsuneUser?> restore() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    _current = _toKitsuneUser(user);
    return _current;
  }

  @override
  Future<KitsuneUser> signIn(String username, String password) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: SupabaseConfig.emailFor(username),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const KitsuneAuthException('Gagal masuk. Coba lagi.');
      }
      _current = _toKitsuneUser(user);
      return _current!;
    } on AuthException catch (error) {
      throw KitsuneAuthException(_messageFor(error));
    } catch (error) {
      throw KitsuneAuthException(
        'Tidak bisa terhubung ke Supabase. Periksa koneksi internet.',
      );
    }
  }

  @override
  Future<KitsuneUser> signUp(String username, String password) async {
    final email = SupabaseConfig.emailFor(username);
    try {
      final response = await _client.auth.signUp(
        email: email,
        password: password,
        data: {'username': username.trim()},
      );

      // When email confirmation is enabled Supabase creates the user but does
      // not return a session. Try to sign in immediately; if the project still
      // requires confirmation the error below explains what to change.
      if (response.session == null) {
        try {
          final signedIn = await _client.auth.signInWithPassword(
            email: email,
            password: password,
          );
          final user = signedIn.user;
          if (user == null) {
            throw const KitsuneAuthException(
              'Akun dibuat, tetapi sesi login tidak tersedia. '
              'Matikan konfirmasi email di Supabase lalu coba masuk.',
            );
          }
          _current = _toKitsuneUser(user);
          return _current!;
        } on AuthException catch (error) {
          throw KitsuneAuthException(
            'Akun dibuat, tetapi belum bisa masuk. ${_messageFor(error)} '
            'Matikan "Confirm email" di Supabase Auth > Providers > Email.',
          );
        }
      }

      final user = response.user;
      if (user == null) {
        throw const KitsuneAuthException('Gagal membuat akun. Coba lagi.');
      }
      _current = _toKitsuneUser(user);
      return _current!;
    } on AuthException catch (error) {
      throw KitsuneAuthException(_messageFor(error));
    } catch (error) {
      throw KitsuneAuthException(
        'Tidak bisa terhubung ke Supabase. Periksa koneksi internet.',
      );
    }
  }

  @override
  Future<KitsuneUser> setPlan({required bool pro, DateTime? until}) async {
    final deadline =
        pro ? (until ?? DateTime.now().add(const Duration(days: 7))) : null;
    try {
      final response = await _client.auth.updateUser(
        UserAttributes(
          data: {
            'plan': pro ? 'pro' : 'free',
            'plan_until': deadline?.toUtc().toIso8601String(),
          },
        ),
      );
      final user = response.user;
      if (user == null) {
        throw const KitsuneAuthException('Gagal memperbarui paket. Coba lagi.');
      }
      _current = _toKitsuneUser(user);
      return _current!;
    } on AuthException catch (error) {
      throw KitsuneAuthException(_messageFor(error));
    } catch (error) {
      if (error is KitsuneAuthException) rethrow;
      throw const KitsuneAuthException(
        'Tidak bisa memperbarui paket. Periksa koneksi internet.',
      );
    }
  }

  @override
  Future<KitsuneUser> updateDisplayName(String name) async {
    try {
      final response = await _client.auth.updateUser(
        UserAttributes(data: {'display_name': name.trim()}),
      );
      final user = response.user;
      if (user == null) {
        throw const KitsuneAuthException('Gagal menyimpan nama. Coba lagi.');
      }
      _current = _toKitsuneUser(user);
      return _current!;
    } on AuthException catch (error) {
      throw KitsuneAuthException(_messageFor(error));
    } catch (error) {
      if (error is KitsuneAuthException) rethrow;
      throw const KitsuneAuthException(
        'Tidak bisa menyimpan nama. Periksa koneksi internet.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Clear the local cache even when the network call fails.
    } finally {
      _current = null;
    }
  }

  @override
  Map<String, dynamic> get preferences {
    final raw = _client.auth.currentUser?.userMetadata?['kitsune_prefs'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const {};
  }

  @override
  Future<void> savePreferences(Map<String, dynamic> data) async {
    if (_client.auth.currentUser == null) return;
    try {
      await _client.auth.updateUser(
        UserAttributes(data: {'kitsune_prefs': data}),
      );
    } catch (_) {
      // Best-effort sync; UI keeps local state if offline.
    }
  }

  KitsuneUser _toKitsuneUser(User user) {
    final metadata = user.userMetadata ?? const {};
    final metadataName = metadata['username']?.toString().trim() ?? '';
    final username = metadataName.isNotEmpty
        ? metadataName
        : SupabaseConfig.usernameFromEmail(user.email);
    final displayName = metadata['display_name']?.toString().trim() ?? '';
    final plan = metadata['plan']?.toString().toLowerCase() ?? '';
    final until = DateTime.tryParse(
      metadata['plan_until']?.toString() ?? '',
    )?.toLocal();
    final isPro =
        plan == 'pro' && (until == null || until.isAfter(DateTime.now()));
    return KitsuneUser(
      id: user.id,
      username: username.isEmpty ? 'Pengguna Kitsune' : username,
      email: user.email,
      displayName: displayName.isEmpty ? null : displayName,
      isPro: isPro,
      proUntil: isPro ? until : null,
    );
  }

  String _messageFor(AuthException error) {
    final code = error.code?.toLowerCase() ?? '';
    final message = error.message.toLowerCase();

    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials')) {
      return 'Username atau password salah.';
    }
    if (code == 'user_already_exists' ||
        message.contains('already registered') ||
        message.contains('already been registered')) {
      return 'Username sudah dipakai.';
    }
    if (code == 'email_not_confirmed' || message.contains('not confirmed')) {
      return 'Akun belum dikonfirmasi. Matikan "Confirm email" di '
          'Supabase Auth > Providers > Email.';
    }
    if (code == 'weak_password' || message.contains('password should be')) {
      return 'Password terlalu lemah. Gunakan minimal 8 karakter.';
    }
    if (code == 'email_address_invalid' ||
        message.contains('invalid format') ||
        message.contains('invalid email')) {
      return 'Username mengandung karakter yang tidak didukung. '
          'Gunakan huruf, angka, titik, garis bawah, atau tanda hubung.';
    }
    if (code == 'over_email_send_rate_limit' ||
        message.contains('rate limit')) {
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    if (message.contains('failed host lookup') ||
        message.contains('socket') ||
        message.contains('timed out') ||
        message.contains('network')) {
      return 'Tidak bisa terhubung ke Supabase. Periksa koneksi internet.';
    }
    return 'Terjadi kesalahan saat masuk. ${error.message}';
  }
}
