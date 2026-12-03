import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads Supabase credentials provided at build time through `--dart-define`
/// or `--dart-define-from-file`.
///
/// The anon key is safe to ship in a client app; row level security in the
/// database protects every row.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// The domain of the internal email used by username/password auth.
  ///
  /// Must be a real, valid TLD: newer Supabase Auth rejects reserved domains
  /// such as `.local` with `email_address_invalid`. No mail is ever sent as
  /// long as "Confirm email" stays disabled in the project.
  static const String emailDomain = 'kitsune.app';

  static bool get isConfigured =>
      url.trim().isNotEmpty && anonKey.trim().isNotEmpty;

  static bool _initialized = false;

  /// Initializes Supabase once when credentials are available.
  ///
  /// Returns `true` when the app can use Supabase, `false` when it should keep
  /// running with the local demo fallback.
  static Future<bool> initialize() async {
    if (!isConfigured) return false;
    if (_initialized) return true;
    try {
      await Supabase.initialize(
        url: url.trim(),
        publishableKey: anonKey.trim(),
      );
      _initialized = true;
      return true;
    } catch (error, stack) {
      debugPrint('Supabase gagal diinisialisasi: $error');
      debugPrintStack(stackTrace: stack);
      return false;
    }
  }

  /// Converts a username into the internal email expected by Supabase Auth.
  static String emailFor(String username) =>
      '${username.trim().toLowerCase()}@$emailDomain';

  /// Reverses [emailFor] for display purposes.
  static String usernameFromEmail(String? email) {
    if (email == null || email.isEmpty) return '';
    final marker = '@$emailDomain';
    final lower = email.toLowerCase();
    if (!lower.endsWith(marker)) return email;
    return email.substring(0, email.length - marker.length);
  }
}
