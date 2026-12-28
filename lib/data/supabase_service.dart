import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../models/approval_models.dart';
import '../models/ledger_models.dart';

/// Thin wrapper around Supabase Auth, CRUD, RPCs, and Realtime sync.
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
  static bool get isSignedIn => currentUser != null;

  static Stream<AuthState> get authStateChanges =>
      client.auth.onAuthStateChange;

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

  /// Loads the entire business state from Supabase for the signed-in user.
  static Future<({LedgerSnapshot snapshot, String businessId})?> fetchSnapshot() async {
    if (!isSignedIn) return null;
    final uid = currentUser!.id;

    final profileRows = await client
        .from('profiles')
        .select()
        .eq('id', uid)
        .limit(1);
    if (profileRows.isEmpty) return null;

    final myProfile = profileRows.first;
    final businessId = myProfile['business_id'] as String;

    final bizFuture = client.from('businesses').select().eq('id', businessId).single();
    final profFuture = client.from('profiles').select().eq('business_id', businessId);
    final contactFuture = client.from('contacts').select().eq('business_id', businessId);
    final entryFuture = client.from('ledger_entries').select().eq('business_id', businessId);
    final paymentFuture = client.from('payments').select().eq('business_id', businessId);
    final receiptFuture = client
        .from('receipt_submissions')
        .select()
        .eq('business_id', businessId)
        .order('created_at', ascending: false);

    final biz = await bizFuture;
    final profList = await profFuture;
    final contactList = await contactFuture;
    final entryList = await entryFuture;
    final paymentList = await paymentFuture;
    final receiptList = await receiptFuture;

    final snapshot = LedgerSnapshot(
      settings: BusinessSettings(
        businessName: biz['name'] as String? ?? 'TradeLedger',
        language: biz['language'] == 'am' ? AppLanguage.am : AppLanguage.en,
        defaultCreditDays: (biz['default_credit_days'] as num?)?.toInt() ?? 14,
        openingCash: (biz['opening_cash'] as num?)?.toDouble() ?? 0,
        defaultEmployeeApprovalLimit:
            (biz['default_employee_approval_limit'] as num?)?.toDouble() ??
                20000,
        ownAccounts: (biz['own_accounts'] as List<dynamic>? ?? [])
            .map((e) => BusinessAccount.fromJson(e as Map<String, dynamic>))
            .toList(),
      ),
      teamMembers: profList.map((m) {
        return TeamMember(
          id: m['id'] as String,
          fullName: m['full_name'] as String? ?? 'Member',
          role: m['role'] == 'admin' ? UserRole.admin : UserRole.employee,
          approvalLimitEtb: (m['approval_limit_etb'] as num?)?.toDouble(),
          telegramUserId: (m['telegram_user_id'] as num?)?.toInt(),
          language: m['language'] == 'am' ? AppLanguage.am : AppLanguage.en,
          isActive: m['is_active'] as bool? ?? true,
        );
      }).toList(),
      activeMemberId: uid,
      contacts: contactList.map((c) {
        return Contact(
          id: c['id'] as String,
          name: c['name'] as String? ?? '',
          role: _parseContactRole(c['role'] as String?),
          phone: c['phone'] as String? ?? '',
          address: c['address'] as String? ?? '',
          creditLimit: (c['credit_limit'] as num?)?.toDouble() ?? 0,
          bankInfo: c['bank_info'] as String? ?? '',
          notes: c['notes'] as String? ?? '',
          createdAt: DateTime.parse(c['created_at'] as String),
        );
      }).toList(),
      entries: entryList.map((e) {
        return LedgerEntry(
          id: e['id'] as String,
          type: e['type'] == 'importerIntake'
              ? LedgerEntryType.importerIntake
              : LedgerEntryType.customerSale,
          contactId: e['contact_id'] as String,
          linkedImporterId: e['linked_importer_id'] as String?,
          itemSummary: e['item_summary'] as String? ?? '',
          amount: (e['amount'] as num).toDouble(),
          issueDate: DateTime.parse(e['issue_date'] as String),
          dueDate: DateTime.parse(e['due_date'] as String),
          note: e['note'] as String? ?? '',
        );
      }).toList(),
      payments: paymentList.map((p) {
        return PaymentRecord(
          id: p['id'] as String,
          type: PaymentType.values.byName(p['type'] as String),
          amount: (p['amount'] as num).toDouble(),
          customerId: p['customer_id'] as String?,
          importerId: p['importer_id'] as String?,
          channel: PaymentChannel.values.byName(
            p['channel'] as String? ?? PaymentChannel.other.name,
          ),
          referenceNo: p['reference_no'] as String? ?? '',
          verificationStatus: VerificationStatus.values.byName(
            p['verification_status'] as String? ??
                VerificationStatus.pending.name,
          ),
          date: DateTime.parse(p['date'] as String),
          note: p['note'] as String? ?? '',
        );
      }).toList(),
      receiptSubmissions: receiptList.map((s) {
        return ReceiptSubmission(
          id: s['id'] as String,
          senderName: s['sender_name'] as String? ?? '',
          receiverName: s['receiver_name'] as String? ?? '',
          receiverAccount: s['receiver_account'] as String? ?? '',
          amount: (s['amount'] as num?)?.toDouble() ?? 0,
          feeAmount: (s['fee_amount'] as num?)?.toDouble() ?? 0,
          paidAt: s['paid_at'] != null
              ? DateTime.parse(s['paid_at'] as String)
              : DateTime.parse(s['created_at'] as String),
          channel: PaymentChannel.values.byName(
            s['channel'] as String? ?? PaymentChannel.other.name,
          ),
          referenceNo: s['reference_no'] as String? ?? '',
          note: s['note'] as String? ?? '',
          suggestedPaymentType: PaymentType.values.byName(
            s['suggested_payment_type'] as String? ??
                PaymentType.directToImporter.name,
          ),
          matchedCustomerId: s['matched_customer_id'] as String?,
          matchedImporterId: s['matched_importer_id'] as String?,
          riskFlags: (s['risk_flags'] as List<dynamic>? ?? [])
              .map((f) => f.toString())
              .toList(),
          confidence: (s['confidence'] as num?)?.toDouble() ?? 0.5,
          status: _parseReceiptStatus(s['status'] as String?),
          submittedByName: 'Telegram Bot',
          reviewedAt: s['reviewed_at'] != null
              ? DateTime.parse(s['reviewed_at'] as String)
              : null,
          imagePath: s['image_path'] as String?,
          createdAt: DateTime.parse(s['created_at'] as String),
        );
      }).toList(),
    );

    return (snapshot: snapshot, businessId: businessId);
  }

  static ContactRole _parseContactRole(String? raw) {
    switch (raw) {
      case 'importer':
        return ContactRole.importer;
      case 'both':
        return ContactRole.both;
      default:
        return ContactRole.customer;
    }
  }

  static ReceiptStatus _parseReceiptStatus(String? raw) {
    switch (raw) {
      case 'approved':
        return ReceiptStatus.approved;
      case 'rejected':
        return ReceiptStatus.rejected;
      default:
        return ReceiptStatus.pendingReview;
    }
  }

  // ---------------------------------------------------------------------------
  // Realtime Subscription
  // ---------------------------------------------------------------------------

  static RealtimeChannel subscribeToBusiness(
    String businessId,
    void Function() onChanged,
  ) {
    final channel = client.channel('tl_sync_$businessId');
    for (final table in [
      'profiles',
      'contacts',
      'ledger_entries',
      'payments',
      'receipt_submissions',
    ]) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'business_id',
          value: businessId,
        ),
        callback: (_) => onChanged(),
      );
    }
    channel.subscribe();
    return channel;
  }

  // ---------------------------------------------------------------------------
  // Cloud Mutations
  // ---------------------------------------------------------------------------

  static Future<void> updateBusiness(
    String businessId,
    BusinessSettings settings,
  ) async {
    await client
        .from('businesses')
        .update({
          'name': settings.businessName,
          'language': settings.language.name,
          'default_credit_days': settings.defaultCreditDays,
          'opening_cash': settings.openingCash,
          'default_employee_approval_limit':
              settings.defaultEmployeeApprovalLimit,
          'own_accounts': settings.ownAccounts.map((a) => a.toJson()).toList(),
        })
        .eq('id', businessId)
        .select('id')
        .single();
  }

  static Future<void> updateProfile(TeamMember member) async {
    await client
        .from('profiles')
        .update({
          'full_name': member.fullName,
          'role': member.role.name,
          'approval_limit_etb': member.approvalLimitEtb,
          'telegram_user_id': member.telegramUserId,
          'language': member.language.name,
          'is_active': member.isActive,
        })
        .eq('id', member.id)
        .select('id, telegram_user_id')
        .single();
  }

  static Future<String> insertContact(String businessId, Contact c) async {
    final row = await client
        .from('contacts')
        .insert({
          'business_id': businessId,
          'name': c.name,
          'role': c.role.name,
          'phone': c.phone,
          'address': c.address,
          'credit_limit': c.creditLimit,
          'bank_info': c.bankInfo,
          'notes': c.notes,
          'created_by': currentUser?.id,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  static Future<void> updateContact(Contact c) async {
    await client.from('contacts').update({
      'name': c.name,
      'role': c.role.name,
      'phone': c.phone,
      'address': c.address,
      'credit_limit': c.creditLimit,
      'bank_info': c.bankInfo,
      'notes': c.notes,
    }).eq('id', c.id);
  }

  static Future<void> deleteContact(String id) async {
    await client.from('contacts').delete().eq('id', id);
  }

  static Future<String> insertLedgerEntry(
    String businessId,
    LedgerEntry e,
  ) async {
    final row = await client
        .from('ledger_entries')
        .insert({
          'business_id': businessId,
          'type': e.type.name,
          'contact_id': e.contactId,
          'linked_importer_id': e.linkedImporterId,
          'item_summary': e.itemSummary,
          'amount': e.amount,
          'issue_date': e.issueDate.toIso8601String(),
          'due_date': e.dueDate.toIso8601String(),
          'note': e.note,
          'created_by': currentUser?.id,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  static Future<void> deleteLedgerEntry(String id) async {
    await client.from('ledger_entries').delete().eq('id', id);
  }

  static Future<String> insertPayment(
    String businessId,
    PaymentRecord p,
  ) async {
    final row = await client
        .from('payments')
        .insert({
          'business_id': businessId,
          'type': p.type.name,
          'amount': p.amount,
          'customer_id': p.customerId,
          'importer_id': p.importerId,
          'channel': p.channel.name,
          'reference_no': p.referenceNo,
          'verification_status': p.verificationStatus.name,
          'approval_status': 'approved',
          'source': 'app',
          'date': p.date.toIso8601String(),
          'note': p.note,
          'created_by': currentUser?.id,
          'approved_by': currentUser?.id,
          'approved_at': DateTime.now().toIso8601String(),
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  static Future<void> updatePaymentVerification(
    String paymentId,
    VerificationStatus status,
  ) async {
    await client
        .from('payments')
        .update({'verification_status': status.name})
        .eq('id', paymentId);
  }

  static Future<void> deletePayment(String id) async {
    await client.from('payments').delete().eq('id', id);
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

  static Future<void> rejectReceiptSubmission(String submissionId) async {
    await client.from('receipt_submissions').update({
      'status': 'rejected',
      'reviewed_by': currentUser?.id,
      'reviewed_at': DateTime.now().toIso8601String(),
    }).eq('id', submissionId);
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
