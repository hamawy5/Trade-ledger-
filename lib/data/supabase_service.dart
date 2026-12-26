import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';

/// Thin wrapper around Supabase Auth, RPCs, and Realtime.
/// Stays inactive when [SupabaseConfig.isConfigured] is false so local/demo
/// builds keep working with zero setup.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;
  static bool get isReady => _initialized && SupabaseConfig.isConfigured;

  static Future<void> initializeIfConfigured() async {
    if (!SupabaseConfig.isConfigured || _initialized) return;
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
    );
    _initialized = true;
  }

  static SupabaseClient get client => Supabase.instance.client;

  static User? get currentUser => isReady ? client.auth.currentUser : null;

  static Future<AuthResponse> signIn(String email, String password) {
    return client.auth.signInWithPassword(email: email, password: password);
  }

  static Future<AuthResponse> signUp(String email, String password) {
    return client.auth.signUp(email: email, password: password);
  }

  static Future<void> signOut() => client.auth.signOut();

  static Future<String> bootstrapBusiness({
    required String businessName,
    required String fullName,
    required String language,
  }) async {
    final res = await client.rpc('bootstrap_business', params: {
      'p_business_name': businessName,
      'p_full_name': fullName,
      'p_language': language,
    });
    return res.toString();
  }

  static Future<String> approveReceiptSubmission({
    required String submissionId,
    required String paymentType,
    String? customerId,
    String? importerId,
    required double amount,
    required String referenceNo,
    String verificationStatus = 'pending',
    String note = '',
  }) async {
    final res = await client.rpc('approve_receipt_submission', params: {
      'p_submission_id': submissionId,
      'p_payment_type': paymentType,
      'p_customer_id': customerId,
      'p_importer_id': importerId,
      'p_amount': amount,
      'p_reference_no': referenceNo,
      'p_verification_status': verificationStatus,
      'p_note': note,
    });
    return res.toString();
  }

  static Future<String?> createSignedReceiptUrl(String imagePath) async {
    if (!isReady) return null;
    try {
      return await client.storage
          .from('receipts')
          .createSignedUrl(imagePath, 600);
    } catch (_) {
      return null;
    }
  }
}
