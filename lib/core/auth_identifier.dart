/// Converts a phone number, username, or email into a Supabase Auth email.
///
/// This lets traders log in with whatever is easiest (`0911...`, `abel`, or
/// `name@domain.com`) without needing a paid SMS OTP gateway.
class AuthIdentifier {
  AuthIdentifier._();

  static const String syntheticDomain = 'tradeledger.local';

  static String toAuthEmail(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.isEmpty) return '';

    // Already an email address
    if (trimmed.contains('@')) return trimmed;

    // Phone number (digits, optional +, spaces, hyphens)
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    final looksLikePhone =
        RegExp(r'^[+0-9\s\-()]+$').hasMatch(trimmed) && digitsOnly.length >= 7;
    if (looksLikePhone) {
      var normalized = digitsOnly;
      // Normalize Ethiopian local format `09...` / `07...` -> `2519...` / `2517...`
      if (normalized.startsWith('0') && normalized.length == 10) {
        normalized = '251${normalized.substring(1)}';
      }
      return 'p_$normalized@$syntheticDomain';
    }

    // Username -> safe lowercase alphanumeric handle
    final safeUser = trimmed.replaceAll(RegExp(r'[^a-z0-9._-]'), '_');
    return 'u_$safeUser@$syntheticDomain';
  }

  static bool isValid(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length < 3) return false;
    if (trimmed.contains('@')) {
      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed);
    }
    return true;
  }
}
