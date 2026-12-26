/// Reads Supabase connection settings from compile-time `--dart-define` values.
///
/// Build/run with:
/// ```bash
/// flutter run \
///   --dart-define=SUPABASE_URL="https://YOUR_REF.supabase.co" \
///   --dart-define=SUPABASE_ANON_KEY="YOUR_ANON_KEY"
/// ```
/// When omitted, TradeLedger runs seamlessly in offline local/demo mode.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
