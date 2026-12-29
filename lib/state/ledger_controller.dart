import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/auth_identifier.dart';
import '../core/formatters.dart';
import '../core/localization.dart';
import '../data/demo_data.dart';
import '../data/ledger_repository.dart';
import '../data/supabase_service.dart';
import '../models/approval_models.dart';
import '../models/ledger_models.dart';
import '../models/store_models.dart';

class LedgerController extends ChangeNotifier {
  LedgerController(this._repository);

  final LedgerRepository _repository;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  bool _usingDemoMode = false;
  bool get usingDemoMode => _usingDemoMode;

  String? _businessId;
  String? get businessId => _businessId;

  RealtimeChannel? _syncChannel;
  bool _syncing = false;
  bool get isSyncing => _syncing;

  bool get isCloudSignedIn =>
      SupabaseService.isReady && SupabaseService.isSignedIn && _businessId != null;

  bool get needsAuthGate =>
      SupabaseService.isReady && !SupabaseService.isSignedIn && !_usingDemoMode;

  List<Contact> _contacts = [];
  List<LedgerEntry> _entries = [];
  List<PaymentRecord> _payments = [];
  List<TeamMember> _teamMembers = [];
  String? _activeMemberId;
  List<ReceiptSubmission> _receiptSubmissions = [];
  List<StoreMaterial> _storeMaterials = [];
  List<StoreVoucher> _storeVouchers = [];
  BusinessSettings _settings = const BusinessSettings();
  bool _isDemoData = false;

  List<Contact> get contacts => List.unmodifiable(_contacts);
  List<LedgerEntry> get entries => List.unmodifiable(_entries);
  List<PaymentRecord> get payments => List.unmodifiable(_payments);
  List<TeamMember> get teamMembers => List.unmodifiable(_teamMembers);
  List<ReceiptSubmission> get receiptSubmissions =>
      List.unmodifiable(_receiptSubmissions);
  List<StoreMaterial> get storeMaterials => List.unmodifiable(
        [..._storeMaterials]
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      );
  List<StoreVoucher> get storeVouchers => List.unmodifiable(
        [..._storeVouchers]..sort((a, b) => b.date.compareTo(a.date)),
      );
  List<ReceiptSubmission> get pendingReceipts => _receiptSubmissions
      .where((r) => r.status == ReceiptStatus.pendingReview)
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  TeamMember get activeMember {
    for (final m in _teamMembers) {
      if (m.id == _activeMemberId) return m;
    }
    if (_teamMembers.isNotEmpty) return _teamMembers.first;
    return const TeamMember(
      id: 'usr_owner',
      fullName: 'Owner',
      role: UserRole.admin,
    );
  }

  BusinessSettings get settings => _settings;
  AppLanguage get language => _settings.language;
  AppStrings get strings => AppStrings(_settings.language);
  bool get isDemoData => _isDemoData;

  List<Contact> get customers =>
      _contacts.where((c) => c.isCustomer).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<Contact> get importers =>
      _contacts.where((c) => c.isImporter).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Future<void> init() async {
    final snapshot = await _repository.load();
    _applySnapshot(snapshot);

    if (SupabaseService.isReady && SupabaseService.isSignedIn) {
      await _loadFromCloud();
    }

    _loaded = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _unsubscribeRealtime();
    super.dispose();
  }

  void _unsubscribeRealtime() {
    if (_syncChannel != null) {
      _syncChannel!.unsubscribe();
      _syncChannel = null;
    }
  }

  String? _lastCloudError;
  String? get lastCloudError => _lastCloudError;

  Future<void> _loadFromCloud() async {
    if (!SupabaseService.isReady || !SupabaseService.isSignedIn) return;
    _syncing = true;
    _lastCloudError = null;
    notifyListeners();
    try {
      var res = await SupabaseService.fetchSnapshot();
      if (res == null) {
        // First sign-in without a profile row -> bootstrap a business
        await SupabaseService.bootstrapBusiness(
          businessName: _settings.businessName == 'TradeLedger Demo'
              ? 'TradeLedger'
              : _settings.businessName,
          fullName: 'Owner',
          language: _settings.language.name,
        );
        res = await SupabaseService.fetchSnapshot();
      }
      if (res != null) {
        _businessId = res.businessId;
        _usingDemoMode = false;
        _applySnapshot(res.snapshot);
        _isDemoData = false;
        await _persist();
        _unsubscribeRealtime();
        _syncChannel = SupabaseService.subscribeToBusiness(
          res.businessId,
          () => refreshFromCloud(),
        );
      }
    } catch (e) {
      _lastCloudError = e.toString();
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  Future<void> refreshFromCloud() async {
    if (!SupabaseService.isReady || !SupabaseService.isSignedIn) return;
    try {
      final res = await SupabaseService.fetchSnapshot();
      if (res != null) {
        _businessId = res.businessId;
        _lastCloudError = null;
        _applySnapshot(res.snapshot);
        _isDemoData = false;
        await _persist();
        notifyListeners();
      }
    } catch (e) {
      _lastCloudError = e.toString();
      notifyListeners();
    }
  }

  void enterDemoMode() {
    _usingDemoMode = true;
    notifyListeners();
  }

  void leaveDemoToAuth() {
    _usingDemoMode = false;
    notifyListeners();
  }

  Future<String?> signInWithIdentifier({
    required String identifier,
    required String password,
  }) async {
    try {
      final email = AuthIdentifier.toAuthEmail(identifier);
      await SupabaseService.signIn(email, password);
      await _loadFromCloud();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signUpWithIdentifier({
    required String fullName,
    required String businessName,
    required String identifier,
    required String password,
    String inviteCode = '',
  }) async {
    try {
      final email = AuthIdentifier.toAuthEmail(identifier);
      final res = await SupabaseService.signUp(email, password);
      if (res.session == null) {
        return strings.authConfirmEmailHint;
      }
      final trimmedCode = inviteCode.trim().toUpperCase();
      final cleanName = fullName.trim().isEmpty ? 'Owner' : fullName.trim();
      if (trimmedCode.isNotEmpty) {
        await SupabaseService.joinBusinessByCode(
          inviteCode: trimmedCode,
          fullName: cleanName,
          language: _settings.language.name,
        );
      } else {
        await SupabaseService.bootstrapBusiness(
          businessName: businessName.trim().isEmpty
              ? 'TradeLedger'
              : businessName.trim(),
          fullName: cleanName,
          language: _settings.language.name,
        );
      }
      await _loadFromCloud();
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<({String? code, String? error})> regenerateInviteCode() async {
    if (!isCloudSignedIn) {
      return (code: null, error: strings.cloudDemoMode);
    }
    try {
      final newCode = await SupabaseService.regenerateInviteCode();
      _settings = _settings.copyWith(inviteCode: newCode);
      notifyListeners();
      await _persist();
      return (code: newCode, error: null);
    } catch (e) {
      return (code: null, error: e.toString());
    }
  }

  Future<void> signOutToAuth() async {
    _unsubscribeRealtime();
    _businessId = null;
    _usingDemoMode = false;
    if (SupabaseService.isReady) {
      await SupabaseService.signOut();
    }
    notifyListeners();
  }

  void _applySnapshot(LedgerSnapshot snapshot) {
    _contacts = List<Contact>.from(snapshot.contacts);
    _entries = List<LedgerEntry>.from(snapshot.entries);
    _payments = List<PaymentRecord>.from(snapshot.payments);
    _teamMembers = snapshot.teamMembers.isNotEmpty
        ? List<TeamMember>.from(snapshot.teamMembers)
        : [
            const TeamMember(
              id: 'usr_owner',
              fullName: 'Owner (Admin)',
              role: UserRole.admin,
            ),
          ];
    _activeMemberId = snapshot.activeMemberId ?? _teamMembers.first.id;
    _receiptSubmissions =
        List<ReceiptSubmission>.from(snapshot.receiptSubmissions);
    _storeMaterials = List<StoreMaterial>.from(snapshot.storeMaterials);
    _storeVouchers = List<StoreVoucher>.from(snapshot.storeVouchers);
    _settings = snapshot.settings;
    _isDemoData = !isCloudSignedIn &&
        snapshot.settings.businessName == 'TradeLedger Demo';
  }

  Future<void> _persist() async {
    await _repository.save(LedgerSnapshot(
      contacts: _contacts,
      entries: _entries,
      payments: _payments,
      teamMembers: _teamMembers,
      activeMemberId: _activeMemberId,
      receiptSubmissions: _receiptSubmissions,
      storeMaterials: _storeMaterials,
      storeVouchers: _storeVouchers,
      settings: _settings,
    ));
  }

  String _nextId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  Contact? contactById(String? id) {
    if (id == null) return null;
    for (final c in _contacts) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // 3-Party Accounting Computations (Single Source of Truth)
  // ---------------------------------------------------------------------------

  double get totalReceivable {
    return customerBalances.fold(0, (sum, b) => sum + b.balance);
  }

  double get totalPayable {
    return importerBalances.fold(0, (sum, b) => sum + b.balance);
  }

  double get netPosition => totalReceivable - totalPayable;

  /// Cash on Hand = openingCash + (Customer -> Trader) - (Trader -> Importer).
  /// Direct-to-Importer pass-through transfers NEVER change Cash on Hand.
  double get cashOnHand {
    var total = _settings.openingCash;
    for (final p in _payments) {
      if (p.verificationStatus != VerificationStatus.confirmed) continue;
      if (p.type == PaymentType.customerToTrader) {
        total += p.amount;
      } else if (p.type == PaymentType.traderToImporter) {
        total -= p.amount;
      }
    }
    return total;
  }

  List<PaymentRecord> get passThroughPayments {
    final list = _payments
        .where((p) => p.type == PaymentType.directToImporter)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  List<PaymentRecord> get pendingPassThroughs => passThroughPayments
      .where((p) => p.verificationStatus == VerificationStatus.pending)
      .toList();

  List<PaymentRecord> get disputedPassThroughs => passThroughPayments
      .where((p) => p.verificationStatus == VerificationStatus.disputed)
      .toList();

  double get pendingPassThroughTotal =>
      pendingPassThroughs.fold(0, (sum, p) => sum + p.amount);

  List<ContactBalance> get customerBalances {
    final result = customers.map(customerBalanceFor).toList();
    result.sort((a, b) {
      if (a.isOverdue != b.isOverdue) return a.isOverdue ? -1 : 1;
      return b.balance.compareTo(a.balance);
    });
    return result;
  }

  List<ContactBalance> get importerBalances {
    final result = importers.map(importerBalanceFor).toList();
    result.sort((a, b) {
      if (a.isOverdue != b.isOverdue) return a.isOverdue ? -1 : 1;
      return b.balance.compareTo(a.balance);
    });
    return result;
  }

  List<ContactBalance> get overdueCustomers =>
      customerBalances.where((b) => b.isOverdue).toList()
        ..sort((a, b) => b.maxDaysOverdue.compareTo(a.maxDaysOverdue));

  List<ContactBalance> get overdueImporters =>
      importerBalances.where((b) => b.isOverdue).toList()
        ..sort((a, b) => b.maxDaysOverdue.compareTo(a.maxDaysOverdue));

  ContactBalance customerBalanceFor(Contact contact) {
    final relevantEntries = _entries
        .where((e) =>
            e.type == LedgerEntryType.customerSale && e.contactId == contact.id)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final relevantPayments = _payments.where((p) =>
        p.customerId == contact.id &&
        (p.type == PaymentType.customerToTrader ||
            p.type == PaymentType.directToImporter));

    return _computeBalance(contact, relevantEntries, relevantPayments);
  }

  ContactBalance importerBalanceFor(Contact contact) {
    final relevantEntries = _entries
        .where((e) =>
            e.type == LedgerEntryType.importerIntake &&
            e.contactId == contact.id)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final relevantPayments = _payments.where((p) =>
        p.importerId == contact.id &&
        (p.type == PaymentType.traderToImporter ||
            p.type == PaymentType.directToImporter));

    return _computeBalance(contact, relevantEntries, relevantPayments);
  }

  ContactBalance _computeBalance(
    Contact contact,
    List<LedgerEntry> sortedEntries,
    Iterable<PaymentRecord> relevantPayments,
  ) {
    final totalCharged = sortedEntries.fold<double>(0, (s, e) => s + e.amount);
    double confirmedPaid = 0;
    double pendingPassThrough = 0;
    double disputedPassThrough = 0;

    for (final p in relevantPayments) {
      if (p.verificationStatus == VerificationStatus.confirmed) {
        confirmedPaid += p.amount;
      } else if (p.verificationStatus == VerificationStatus.pending &&
          p.type == PaymentType.directToImporter) {
        pendingPassThrough += p.amount;
      } else if (p.verificationStatus == VerificationStatus.disputed &&
          p.type == PaymentType.directToImporter) {
        disputedPassThrough += p.amount;
      }
    }

    // FIFO allocation of confirmed payments against entries ordered by dueDate
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    double remainingCredit = confirmedPaid;
    double overdueAmount = 0;
    int maxDaysOverdue = 0;
    DateTime? nextDueDate;

    for (final entry in sortedEntries) {
      final applied =
          remainingCredit >= entry.amount ? entry.amount : remainingCredit;
      remainingCredit -= applied;
      final unpaid = entry.amount - applied;

      if (unpaid > 0.01) {
        final dueDay = DateTime(
          entry.dueDate.year,
          entry.dueDate.month,
          entry.dueDate.day,
        );
        if (dueDay.isBefore(today)) {
          overdueAmount += unpaid;
          final days = today.difference(dueDay).inDays;
          if (days > maxDaysOverdue) maxDaysOverdue = days;
        }
        if (nextDueDate == null || dueDay.isBefore(nextDueDate)) {
          nextDueDate = dueDay;
        }
      }
    }

    return ContactBalance(
      contact: contact,
      totalCharged: totalCharged,
      confirmedPaid: confirmedPaid,
      pendingPassThrough: pendingPassThrough,
      disputedPassThrough: disputedPassThrough,
      overdueAmount: overdueAmount,
      maxDaysOverdue: maxDaysOverdue,
      nextDueDate: nextDueDate,
      entryCount: sortedEntries.length,
    );
  }

  /// Most recent linked importer for a customer (speeds up pass-through form).
  String? suggestedImporterForCustomer(String customerId) {
    final sales = _entries
        .where((e) =>
            e.type == LedgerEntryType.customerSale &&
            e.contactId == customerId &&
            e.linkedImporterId != null)
        .toList()
      ..sort((a, b) => b.issueDate.compareTo(a.issueDate));
    if (sales.isNotEmpty) return sales.first.linkedImporterId;
    return importers.isNotEmpty ? importers.first.id : null;
  }

  List<TimelineItem> timelineForContact(String contactId) {
    final items = <TimelineItem>[];
    for (final e in _entries.where((e) => e.contactId == contactId)) {
      items.add(TimelineItem(date: e.issueDate, id: e.id, entry: e));
    }
    for (final p in _payments.where(
      (p) => p.customerId == contactId || p.importerId == contactId,
    )) {
      items.add(TimelineItem(date: p.date, id: p.id, payment: p));
    }
    items.sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  List<TimelineItem> get recentActivity {
    final items = <TimelineItem>[
      ..._entries.map((e) => TimelineItem(date: e.issueDate, id: e.id, entry: e)),
      ..._payments.map((p) => TimelineItem(date: p.date, id: p.id, payment: p)),
    ];
    items.sort((a, b) => b.date.compareTo(a.date));
    return items.take(8).toList();
  }

  // ---------------------------------------------------------------------------
  // Shareable Statement & Reminder Builders
  // ---------------------------------------------------------------------------

  String buildStatementText(Contact contact, {required bool isImporterView}) {
    final s = strings;
    final bal = isImporterView
        ? importerBalanceFor(contact)
        : customerBalanceFor(contact);
    final lines = <String>[
      '${_settings.businessName} — ${s.statementTitle}',
      '${contact.name}${contact.phone.isNotEmpty ? " (${contact.phone})" : ""}',
      '${s.fieldDate}: ${AppFormatters.shortDate(DateTime.now())}',
      '────────────────────────',
      '${s.totalCharged}: ${AppFormatters.etb(bal.totalCharged)}',
      '${s.totalConfirmed}: ${AppFormatters.etb(bal.confirmedPaid)}',
    ];
    if (bal.pendingPassThrough > 0) {
      lines.add(
        '${s.statusPending}: ${AppFormatters.etb(bal.pendingPassThrough)}',
      );
    }
    lines
      ..add('${s.remainingBalance}: ${AppFormatters.etb(bal.balance)}')
      ..add('────────────────────────');

    final items = timelineForContact(contact.id).take(10).toList();
    for (final item in items) {
      final dateStr = AppFormatters.dayMonth(item.date);
      if (item.entry != null) {
        final e = item.entry!;
        lines.add('• $dateStr · ${e.itemSummary}: +${AppFormatters.etb(e.amount)}');
      } else if (item.payment != null) {
        final p = item.payment!;
        final ref = p.referenceNo.isNotEmpty ? ' [${p.referenceNo}]' : '';
        final statusTag = p.type == PaymentType.directToImporter &&
                p.verificationStatus != VerificationStatus.confirmed
            ? ' (${p.verificationStatus == VerificationStatus.pending ? s.filterPending : s.filterDisputed})'
            : '';
        lines.add(
          '• $dateStr · ${s.paymentTypeLabel(p.type)} (${s.channelLabel(p.channel)})$ref: -${AppFormatters.etb(p.amount)}$statusTag',
        );
      }
    }
    return lines.join('\n');
  }

  String buildReminderText(Contact contact) {
    final bal = customerBalanceFor(contact);
    final amountStr = AppFormatters.etb(bal.balance);
    if (language == AppLanguage.am) {
      final dueNote = bal.isOverdue
          ? ' (${bal.maxDaysOverdue} ቀን ዘግይቷል)'
          : '';
      return 'ሰላም ${contact.name}፣ ከ${_settings.businessName} ቀሪ ሂሳብዎ $amountStr$dueNote መሆኑን በአክብሮት እናስታውሳለን። ቀጥታ ለአስመጪ ከላኩ እባክዎ የደረሰኝ ቁጥሩን ያጋሩን። እናመሰግናለን።';
    }
    final dueNote =
        bal.isOverdue ? ' (${bal.maxDaysOverdue} days overdue)' : '';
    return 'Hello ${contact.name}, polite reminder from ${_settings.businessName} that your remaining balance is $amountStr$dueNote. If you transfer directly to the importer, please share the bank/Telebirr reference number. Thank you!';
  }

  // ---------------------------------------------------------------------------
  // Mutations (Persisted Immediately)
  // ---------------------------------------------------------------------------

  Future<void> toggleLanguage() async {
    final next =
        _settings.language == AppLanguage.en ? AppLanguage.am : AppLanguage.en;
    _settings = _settings.copyWith(language: next);
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.updateBusiness(_businessId!, _settings);
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (_settings.language == language) return;
    _settings = _settings.copyWith(language: language);
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.updateBusiness(_businessId!, _settings);
    }
  }

  Future<void> updateSettings({
    required String businessName,
    required int defaultCreditDays,
    required double openingCash,
  }) async {
    _settings = _settings.copyWith(
      businessName: businessName.trim().isEmpty
          ? 'TradeLedger'
          : businessName.trim(),
      defaultCreditDays: defaultCreditDays.clamp(1, 365),
      openingCash: openingCash,
    );
    _isDemoData = !isCloudSignedIn &&
        _settings.businessName == 'TradeLedger Demo';
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.updateBusiness(_businessId!, _settings);
    }
  }

  Future<Contact> addContact({
    required String name,
    required ContactRole role,
    required String phone,
    String address = '',
    double creditLimit = 0,
    String bankInfo = '',
    List<BusinessAccount> extraAccounts = const [],
    String notes = '',
  }) async {
    final draft = Contact(
      id: _nextId('cnt'),
      name: name.trim(),
      role: role,
      phone: phone.trim(),
      address: address.trim(),
      creditLimit: creditLimit,
      bankInfo: bankInfo.trim(),
      extraAccounts: extraAccounts,
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );
    final contact = isCloudSignedIn
        ? Contact(
            id: await SupabaseService.insertContact(_businessId!, draft),
            name: draft.name,
            role: draft.role,
            phone: draft.phone,
            address: draft.address,
            creditLimit: draft.creditLimit,
            bankInfo: draft.bankInfo,
            extraAccounts: draft.extraAccounts,
            notes: draft.notes,
            createdAt: draft.createdAt,
          )
        : draft;
    _contacts.add(contact);
    notifyListeners();
    await _persist();
    return contact;
  }

  Future<void> addExtraAccountToContact(
    String contactId,
    BusinessAccount account,
  ) async {
    final contact = contactById(contactId);
    if (contact == null) return;
    final cleanNum = account.accountNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final cleanHolder = account.holderName.trim().toLowerCase();
    final alreadyExists = contact.extraAccounts.any((existing) {
      final exNum = existing.accountNumber.replaceAll(RegExp(r'[^0-9]'), '');
      final exHolder = existing.holderName.trim().toLowerCase();
      if (cleanNum.length >= 6 && exNum.length >= 6) {
        return exNum.endsWith(cleanNum.substring(cleanNum.length - 6)) ||
            cleanNum.endsWith(exNum.substring(exNum.length - 6));
      }
      return cleanHolder.isNotEmpty && exHolder == cleanHolder;
    });
    if (alreadyExists) return;
    final updated = contact.copyWith(
      extraAccounts: [...contact.extraAccounts, account],
    );
    await updateContact(updated);
  }

  Future<void> updateContact(Contact updated) async {
    final idx = _contacts.indexWhere((c) => c.id == updated.id);
    if (idx == -1) return;
    _contacts[idx] = updated;
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.updateContact(updated);
    }
  }

  Future<void> deleteContact(String contactId) async {
    _contacts.removeWhere((c) => c.id == contactId);
    _entries.removeWhere((e) => e.contactId == contactId);
    _payments.removeWhere(
      (p) => p.customerId == contactId || p.importerId == contactId,
    );
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.deleteContact(contactId);
    }
  }

  Future<void> addLedgerEntry({
    required LedgerEntryType type,
    required String contactId,
    String? linkedImporterId,
    required String itemSummary,
    required double amount,
    required DateTime issueDate,
    required DateTime dueDate,
    String note = '',
  }) async {
    final draft = LedgerEntry(
      id: _nextId('ent'),
      type: type,
      contactId: contactId,
      linkedImporterId: linkedImporterId,
      itemSummary: itemSummary.trim(),
      amount: amount,
      issueDate: issueDate,
      dueDate: dueDate,
      note: note.trim(),
    );
    final entry = isCloudSignedIn
        ? LedgerEntry(
            id: await SupabaseService.insertLedgerEntry(_businessId!, draft),
            type: draft.type,
            contactId: draft.contactId,
            linkedImporterId: draft.linkedImporterId,
            itemSummary: draft.itemSummary,
            amount: draft.amount,
            issueDate: draft.issueDate,
            dueDate: draft.dueDate,
            note: draft.note,
          )
        : draft;
    _entries.add(entry);
    notifyListeners();
    await _persist();
  }

  Future<String?> deleteLedgerEntry(String entryId) async {
    final idx = _entries.indexWhere((e) => e.id == entryId);
    if (idx == -1) return null;
    if (isCloudSignedIn) {
      try {
        await SupabaseService.deleteLedgerEntry(entryId);
      } catch (e) {
        return e.toString();
      }
    }
    _entries.removeAt(idx);
    notifyListeners();
    await _persist();
    return null;
  }

  Future<PaymentRecord> addPayment({
    required PaymentType type,
    required double amount,
    String? customerId,
    String? importerId,
    required PaymentChannel channel,
    String referenceNo = '',
    String senderName = '',
    String receiverName = '',
    String receiverAccount = '',
    String source = 'app',
    required VerificationStatus verificationStatus,
    required DateTime date,
    String note = '',
  }) async {
    final draft = PaymentRecord(
      id: _nextId('pay'),
      type: type,
      amount: amount,
      customerId: type == PaymentType.traderToImporter ? null : customerId,
      importerId: type == PaymentType.customerToTrader ? null : importerId,
      channel: channel,
      referenceNo: referenceNo.trim(),
      senderName: senderName.trim(),
      receiverName: receiverName.trim(),
      receiverAccount: receiverAccount.trim(),
      source: source,
      verificationStatus: type == PaymentType.directToImporter
          ? verificationStatus
          : VerificationStatus.confirmed,
      date: date,
      note: note.trim(),
    );
    final payment = isCloudSignedIn
        ? PaymentRecord(
            id: await SupabaseService.insertPayment(_businessId!, draft),
            type: draft.type,
            amount: draft.amount,
            customerId: draft.customerId,
            importerId: draft.importerId,
            channel: draft.channel,
            referenceNo: draft.referenceNo,
            senderName: draft.senderName,
            receiverName: draft.receiverName,
            receiverAccount: draft.receiverAccount,
            source: draft.source,
            verificationStatus: draft.verificationStatus,
            date: draft.date,
            note: draft.note,
          )
        : draft;
    _payments.add(payment);
    notifyListeners();
    await _persist();
    return payment;
  }

  Future<void> updateVerificationStatus(
    String paymentId,
    VerificationStatus status,
  ) async {
    final idx = _payments.indexWhere((p) => p.id == paymentId);
    if (idx == -1) return;
    _payments[idx] = _payments[idx].copyWith(verificationStatus: status);
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.updatePaymentVerification(paymentId, status);
    }
  }

  Future<String?> deletePayment(String paymentId) async {
    final idx = _payments.indexWhere((p) => p.id == paymentId);
    if (idx == -1) return null;
    if (isCloudSignedIn) {
      try {
        await SupabaseService.deletePayment(paymentId);
      } catch (e) {
        return e.toString();
      }
    }
    _payments.removeAt(idx);
    // Clear createdPaymentId link on any receipt pointing to this payment
    for (var i = 0; i < _receiptSubmissions.length; i++) {
      if (_receiptSubmissions[i].createdPaymentId == paymentId) {
        _receiptSubmissions[i] = _receiptSubmissions[i].copyWith(
          clearCreatedPaymentId: true,
        );
      }
    }
    notifyListeners();
    await _persist();
    return null;
  }

  String exportJsonBackup() {
    return LedgerSnapshot(
      contacts: _contacts,
      entries: _entries,
      payments: _payments,
      teamMembers: _teamMembers,
      activeMemberId: _activeMemberId,
      receiptSubmissions: _receiptSubmissions,
      storeMaterials: _storeMaterials,
      storeVouchers: _storeVouchers,
      settings: _settings,
    ).toJsonString();
  }

  Future<void> loadDemoData() async {
    final currentLang = _settings.language;
    final demo = DemoData.createSnapshot();
    _applySnapshot(LedgerSnapshot(
      contacts: demo.contacts,
      entries: demo.entries,
      payments: demo.payments,
      teamMembers: demo.teamMembers,
      activeMemberId: demo.activeMemberId,
      receiptSubmissions: demo.receiptSubmissions,
      storeMaterials: demo.storeMaterials,
      storeVouchers: demo.storeVouchers,
      settings: demo.settings.copyWith(language: currentLang),
    ));
    notifyListeners();
    await _persist();
  }

  Future<void> clearAllData() async {
    final currentLang = _settings.language;
    _contacts = [];
    _entries = [];
    _payments = [];
    _receiptSubmissions = [];
    _storeMaterials = [];
    _storeVouchers = [];
    _settings = BusinessSettings(
      businessName: 'TradeLedger',
      language: currentLang,
      defaultCreditDays: _settings.defaultCreditDays,
      openingCash: 0,
      defaultEmployeeApprovalLimit: _settings.defaultEmployeeApprovalLimit,
    );
    _isDemoData = false;
    notifyListeners();
    await _persist();
  }

  // ---------------------------------------------------------------------------
  // Phase 1.5 — Multi-Admin, Employee ETB Limits & Telegram Receipt Approvals
  // ---------------------------------------------------------------------------

  bool hasDuplicateReference(String ref) {
    final norm = ref.trim().toUpperCase();
    if (norm.isEmpty) return false;
    return _payments.any((p) => p.referenceNo.trim().toUpperCase() == norm);
  }

  Future<void> setActiveMember(String memberId) async {
    if (!_teamMembers.any((m) => m.id == memberId)) return;
    _activeMemberId = memberId;
    notifyListeners();
    await _persist();
  }

  Future<String?> updateDefaultEmployeeLimit(double limitEtb) async {
    final prev = _settings;
    final next = _settings.copyWith(
      defaultEmployeeApprovalLimit: limitEtb < 0 ? 0 : limitEtb,
    );
    _settings = next;
    notifyListeners();
    if (isCloudSignedIn) {
      try {
        await SupabaseService.updateBusiness(_businessId!, next);
      } catch (e) {
        _settings = prev;
        notifyListeners();
        return e.toString();
      }
    }
    await _persist();
    return null;
  }

  Future<String?> saveOwnAccounts(List<BusinessAccount> accounts) async {
    final prev = _settings;
    final next = _settings.copyWith(ownAccounts: accounts);
    _settings = next;
    notifyListeners();
    if (isCloudSignedIn) {
      try {
        await SupabaseService.updateBusiness(_businessId!, next);
      } catch (e) {
        _settings = prev;
        notifyListeners();
        final msg = e.toString();
        if (msg.contains('own_accounts')) {
          return 'Run supabase/migrations/0002_own_accounts.sql in Supabase SQL Editor first.';
        }
        return msg;
      }
    }
    await _persist();
    return null;
  }

  Future<String?> addOwnAccount({
    required String label,
    required PaymentChannel channel,
    required String accountNumber,
    String holderName = '',
  }) {
    final updated = [
      ..._settings.ownAccounts,
      BusinessAccount(
        id: _nextId('acc'),
        label: label.trim(),
        channel: channel,
        accountNumber: accountNumber.trim(),
        holderName: holderName.trim(),
      ),
    ];
    return saveOwnAccounts(updated);
  }

  Future<String?> updateOwnAccount(BusinessAccount account) {
    final updated = _settings.ownAccounts
        .map((a) => a.id == account.id ? account : a)
        .toList();
    return saveOwnAccounts(updated);
  }

  Future<String?> deleteOwnAccount(String accountId) {
    final updated =
        _settings.ownAccounts.where((a) => a.id != accountId).toList();
    return saveOwnAccounts(updated);
  }

  Future<void> addTeamMember({
    required String fullName,
    required UserRole role,
    double? approvalLimitEtb,
    int? telegramUserId,
    AppLanguage? language,
  }) async {
    _teamMembers.add(TeamMember(
      id: _nextId('usr'),
      fullName: fullName.trim(),
      role: role,
      approvalLimitEtb: role == UserRole.admin ? null : approvalLimitEtb,
      telegramUserId: telegramUserId,
      language: language ?? _settings.language,
    ));
    notifyListeners();
    await _persist();
  }

  Future<String?> updateTeamMember(TeamMember updated) async {
    final idx = _teamMembers.indexWhere((m) => m.id == updated.id);
    if (idx == -1) return 'Team member not found';
    final prev = _teamMembers[idx];
    if (isCloudSignedIn) {
      try {
        await SupabaseService.updateProfile(updated);
      } catch (e) {
        _teamMembers[idx] = prev;
        notifyListeners();
        return e.toString();
      }
    }
    _teamMembers[idx] = updated;
    notifyListeners();
    await _persist();
    return null;
  }

  /// Matches a receipt sender/receiver against saved contacts using primary
  /// bankInfo, contact name, AND all extraAccounts (friend payers & multi-bank accounts).
  Contact? suggestContactForReceipt({
    required bool isImporter,
    required String name,
    required String account,
  }) {
    final pool = isImporter ? importers : customers;
    final cleanDigits = account.replaceAll(RegExp(r'[^0-9]'), '');
    final lowerName = name.trim().toLowerCase();
    final combined = '$lowerName $cleanDigits';
    if (combined.trim().isEmpty) return null;

    Contact? bestContact;
    var bestScore = 0;

    for (final c in pool) {
      var score = 0;

      // 1. Primary bank_info digits match
      final bankDigits = c.bankInfo.replaceAll(RegExp(r'[^0-9]'), '');
      if (bankDigits.length >= 6 && cleanDigits.length >= 6) {
        final tailA = bankDigits.substring(bankDigits.length - 6);
        final tailB = cleanDigits.substring(cleanDigits.length - 6);
        if (tailA == tailB) score = 100;
      }

      // 2. Extra accounts (multiple importer bank accounts / friend payers)
      for (final acc in c.extraAccounts) {
        final accDigits = acc.accountNumber.replaceAll(RegExp(r'[^0-9]'), '');
        if (accDigits.length >= 6 && cleanDigits.length >= 6) {
          final tailA = accDigits.substring(accDigits.length - 6);
          final tailB = cleanDigits.substring(cleanDigits.length - 6);
          if (tailA == tailB && score < 100) score = 100;
        }
        final holderTokens = acc.holderName
            .toLowerCase()
            .split(RegExp(r'\s+'))
            .where((t) => t.length >= 3)
            .toList();
        if (holderTokens.isNotEmpty &&
            holderTokens.every((t) => lowerName.contains(t))) {
          if (score < 85) score = 85;
        } else if (holderTokens.any((t) => t.length >= 4 && lowerName.contains(t))) {
          if (score < 35) score = 35;
        }
        final labelTokens = acc.label
            .toLowerCase()
            .split(RegExp(r'\s+'))
            .where((t) => t.length >= 4)
            .toList();
        if (labelTokens.isNotEmpty &&
            labelTokens.every((t) => lowerName.contains(t))) {
          if (score < 70) score = 70;
        }
      }

      // 3. Contact primary name tokens
      final nameTokens = c.name
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((t) => t.length >= 3)
          .toList();
      if (nameTokens.isNotEmpty &&
          nameTokens.every((t) => lowerName.contains(t))) {
        if (score < 80) score = 80;
      } else if (nameTokens.any((t) => t.length >= 3 && lowerName.contains(t))) {
        if (score < 20) score = 20;
      }

      if (score > bestScore) {
        bestScore = score;
        bestContact = c;
      }
    }

    return bestScore >= 20 ? bestContact : null;
  }

  /// Approves a Telegram OCR receipt submission (with any edits from the reviewer)
  /// and records the payment. Optionally saves sender/receiver aliases to contacts.
  /// Returns `null` on success, or a localized error message if blocked.
  Future<String?> approveReceipt(
    ReceiptSubmission sub, {
    bool forceDuplicateOverride = false,
    bool saveSenderToCustomer = false,
    bool saveReceiverToImporter = false,
  }) async {
    final actor = activeMember;
    final s = strings;

    if (sub.requiresAdminFor(actor, _settings.defaultEmployeeApprovalLimit)) {
      return s.adminRequiredNotice;
    }

    if (!forceDuplicateOverride && hasDuplicateReference(sub.referenceNo)) {
      return s.duplicateRefBlocked;
    }

    // Persist any learned friend/extra-account aliases before/alongside approval
    if (saveSenderToCustomer &&
        sub.matchedCustomerId != null &&
        sub.suggestedPaymentType != PaymentType.traderToImporter &&
        (sub.senderName.trim().isNotEmpty || sub.senderAccount.trim().isNotEmpty)) {
      await addExtraAccountToContact(
        sub.matchedCustomerId!,
        BusinessAccount(
          id: _nextId('alt'),
          label: sub.senderName.trim().isNotEmpty
              ? sub.senderName.trim()
              : s.channelLabel(sub.channel),
          channel: sub.channel,
          accountNumber: sub.senderAccount.trim(),
          holderName: sub.senderName.trim(),
        ),
      );
    }

    if (saveReceiverToImporter &&
        sub.matchedImporterId != null &&
        sub.suggestedPaymentType != PaymentType.customerToTrader &&
        (sub.receiverName.trim().isNotEmpty ||
            sub.receiverAccount.trim().isNotEmpty)) {
      await addExtraAccountToContact(
        sub.matchedImporterId!,
        BusinessAccount(
          id: _nextId('alt'),
          label: sub.receiverName.trim().isNotEmpty
              ? sub.receiverName.trim()
              : s.channelLabel(sub.channel),
          channel: sub.channel,
          accountNumber: sub.receiverAccount.trim(),
          holderName: sub.receiverName.trim(),
        ),
      );
    }

    if (isCloudSignedIn) {
      try {
        await SupabaseService.approveReceiptSubmission(
          submissionId: sub.id,
          paymentType: sub.suggestedPaymentType.name,
          channel: sub.channel.name,
          customerId: sub.suggestedPaymentType == PaymentType.traderToImporter
              ? null
              : sub.matchedCustomerId,
          importerId: sub.suggestedPaymentType == PaymentType.customerToTrader
              ? null
              : sub.matchedImporterId,
          amount: sub.amount,
          referenceNo: sub.referenceNo,
          senderName: sub.senderName,
          receiverName: sub.receiverName,
          receiverAccount: sub.receiverAccount,
          verificationStatus:
              sub.suggestedPaymentType == PaymentType.directToImporter
                  ? 'pending'
                  : 'confirmed',
          note: sub.note,
        );
        await refreshFromCloud();
        return null;
      } on PostgrestException catch (e) {
        return e.message;
      }
    }

    final paymentType = sub.suggestedPaymentType;
    final createdPayment = await addPayment(
      type: paymentType,
      amount: sub.amount,
      customerId: paymentType == PaymentType.traderToImporter
          ? null
          : sub.matchedCustomerId,
      importerId: paymentType == PaymentType.customerToTrader
          ? null
          : sub.matchedImporterId,
      channel: sub.channel,
      referenceNo: sub.referenceNo,
      senderName: sub.senderName,
      receiverName: sub.receiverName,
      receiverAccount: sub.receiverAccount,
      source: 'telegram',
      verificationStatus: paymentType == PaymentType.directToImporter
          ? VerificationStatus.pending
          : VerificationStatus.confirmed,
      date: sub.paidAt,
      note: sub.note.isNotEmpty
          ? '${sub.note} (Telegram · Approved by ${actor.fullName})'
          : 'Telegram receipt · Approved by ${actor.fullName}',
    );

    final idx = _receiptSubmissions.indexWhere((r) => r.id == sub.id);
    if (idx != -1) {
      _receiptSubmissions[idx] = sub.copyWith(
        status: ReceiptStatus.approved,
        reviewedByName: actor.fullName,
        reviewedAt: DateTime.now(),
        createdPaymentId: createdPayment.id,
      );
      notifyListeners();
      await _persist();
    }
    return null;
  }

  /// Atomically deletes a mistakenly approved Telegram receipt and removes its
  /// linked payment from balances (freeing the reference number & image hash).
  Future<String?> deleteApprovedReceipt(ReceiptSubmission sub) async {
    if (!activeMember.isAdmin) {
      return strings.adminOnlyDelete;
    }
    if (isCloudSignedIn) {
      try {
        await SupabaseService.deleteApprovedReceipt(sub.id);
        await refreshFromCloud();
        return null;
      } catch (e) {
        return e.toString();
      }
    }

    if (sub.createdPaymentId != null) {
      _payments.removeWhere((p) => p.id == sub.createdPaymentId);
    } else if (sub.referenceNo.trim().isNotEmpty) {
      final norm = sub.referenceNo.trim().toUpperCase();
      _payments.removeWhere(
        (p) =>
            p.source == 'telegram' &&
            p.referenceNo.trim().toUpperCase() == norm,
      );
    }
    _receiptSubmissions.removeWhere((r) => r.id == sub.id);
    notifyListeners();
    await _persist();
    return null;
  }

  Future<String?> deleteReceiptSubmission(ReceiptSubmission sub) async {
    if (sub.status == ReceiptStatus.approved) {
      return deleteApprovedReceipt(sub);
    }
    if (!activeMember.isAdmin) {
      return strings.adminOnlyDelete;
    }
    if (isCloudSignedIn) {
      try {
        await SupabaseService.deleteReceiptSubmission(sub.id);
      } catch (e) {
        return e.toString();
      }
    }
    _receiptSubmissions.removeWhere((r) => r.id == sub.id);
    notifyListeners();
    await _persist();
    return null;
  }

  Future<void> rejectReceipt(String submissionId) async {
    final idx = _receiptSubmissions.indexWhere((r) => r.id == submissionId);
    if (idx == -1) return;
    _receiptSubmissions[idx] = _receiptSubmissions[idx].copyWith(
      status: ReceiptStatus.rejected,
      reviewedByName: activeMember.fullName,
      reviewedAt: DateTime.now(),
    );
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.rejectReceiptSubmission(submissionId);
    }
  }

  // ---------------------------------------------------------------------------
  // Phase 2 — StoreHouse (Pure Store Management — Zero ETB Debt Side-Effects)
  // ---------------------------------------------------------------------------

  StoreMaterial? materialById(String? id) {
    if (id == null) return null;
    for (final m in _storeMaterials) {
      if (m.id == id) return m;
    }
    return null;
  }

  List<StoreMaterial> get lowStockMaterials =>
      storeMaterials.where((m) => m.isLowStock).toList();

  List<StoreMaterial> get finishedMaterials =>
      storeMaterials.where((m) => m.isFinished).toList();

  List<StoreMaterial> get inStockMaterials =>
      storeMaterials.where((m) => m.isInStock).toList();

  List<MaterialMovementStat> get topMovedMaterials {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final stats = <String, ({double totalIn, double totalOut, int count})>{};
    for (final v in _storeVouchers) {
      if (v.date.isBefore(cutoff)) continue;
      for (final item in v.items) {
        final prev = stats[item.materialId] ?? (totalIn: 0, totalOut: 0, count: 0);
        stats[item.materialId] = (
          totalIn: prev.totalIn + (item.qtyDelta > 0 ? item.qtyDelta : 0),
          totalOut: prev.totalOut + (item.qtyDelta < 0 ? item.qtyDelta.abs() : 0),
          count: prev.count + 1,
        );
      }
    }
    final list = <MaterialMovementStat>[];
    for (final entry in stats.entries) {
      final mat = materialById(entry.key);
      if (mat == null) continue;
      list.add(MaterialMovementStat(
        material: mat,
        totalIn: entry.value.totalIn,
        totalOut: entry.value.totalOut,
        voucherCount: entry.value.count,
      ));
    }
    list.sort(
      (a, b) => (b.totalOut + b.totalIn).compareTo(a.totalOut + a.totalIn),
    );
    return list.take(5).toList();
  }

  List<StoreVoucher> vouchersForMaterial(String materialId) {
    return storeVouchers
        .where((v) => v.items.any((i) => i.materialId == materialId))
        .toList();
  }

  String _nextVoucherNo(StoreMovementType type) {
    final prefix = type == StoreMovementType.stockIn
        ? 'IN'
        : type == StoreMovementType.stockOut
            ? 'OUT'
            : 'ADJ';
    final count = _storeVouchers.where((v) => v.type == type).length + 1;
    return '$prefix-${count.toString().padLeft(4, '0')}';
  }

  Future<StoreMaterial> addStoreMaterial({
    required String name,
    String category = '',
    String unit = 'pcs',
    String midUnit = '',
    double unitsPerMid = 1,
    String packUnit = '',
    double unitsPerPack = 1,
    double lowStockThreshold = 5,
    double openingQty = 0,
    List<StoreVariant> variants = const [],
    String notes = '',
  }) async {
    final cleanBase = unit.trim().isEmpty ? 'pcs' : unit.trim();
    final cleanPack = packUnit.trim();
    final validPack = cleanPack.isNotEmpty &&
        cleanPack.toLowerCase() != cleanBase.toLowerCase() &&
        unitsPerPack > 1;
    final cleanMid = midUnit.trim();
    final validMid = cleanMid.isNotEmpty &&
        cleanMid.toLowerCase() != cleanBase.toLowerCase() &&
        cleanMid.toLowerCase() != cleanPack.toLowerCase() &&
        unitsPerMid > 1 &&
        (!validPack || unitsPerPack > unitsPerMid);

    final draft = StoreMaterial(
      id: _nextId('mat'),
      name: name.trim(),
      category: category.trim(),
      unit: cleanBase,
      midUnit: validMid ? cleanMid : '',
      unitsPerMid: validMid ? unitsPerMid : 1.0,
      packUnit: validPack ? cleanPack : '',
      unitsPerPack: validPack ? unitsPerPack : 1.0,
      lowStockThreshold: lowStockThreshold < 0 ? 0 : lowStockThreshold,
      currentQty: variants.isNotEmpty
          ? variants.fold<double>(0, (s, v) => s + v.currentQty)
          : (openingQty < 0 ? 0 : openingQty),
      variants: variants,
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );
    final material = isCloudSignedIn
        ? StoreMaterial(
            id: await SupabaseService.insertStoreMaterial(_businessId!, draft),
            name: draft.name,
            category: draft.category,
            unit: draft.unit,
            midUnit: draft.midUnit,
            unitsPerMid: draft.unitsPerMid,
            packUnit: draft.packUnit,
            unitsPerPack: draft.unitsPerPack,
            lowStockThreshold: draft.lowStockThreshold,
            currentQty: draft.currentQty,
            variants: draft.variants,
            notes: draft.notes,
            createdAt: draft.createdAt,
          )
        : draft;
    _storeMaterials.add(material);
    notifyListeners();
    await _persist();
    return material;
  }

  Future<void> updateStoreMaterial(StoreMaterial updated) async {
    final idx = _storeMaterials.indexWhere((m) => m.id == updated.id);
    if (idx == -1) return;
    final normalized = updated.copyWith(currentQty: updated.effectiveQty);
    _storeMaterials[idx] = normalized;
    notifyListeners();
    await _persist();
    if (isCloudSignedIn) {
      await SupabaseService.updateStoreMaterial(normalized);
    }
  }

  Future<String?> deleteStoreMaterial(String materialId) async {
    if (isCloudSignedIn) {
      try {
        await SupabaseService.deleteStoreMaterial(materialId);
      } catch (e) {
        return e.toString();
      }
    }
    _storeMaterials.removeWhere((m) => m.id == materialId);
    notifyListeners();
    await _persist();
    return null;
  }

  /// Creates a multi-item IN / OUT / Adjustment voucher supporting:
  /// • 2-tier or 3-tier unit conversion (`carton → packet → pcs`)
  /// • Material variants (e.g. `Lead Roll` → `150g`, `200g`, `250g`)
  Future<({StoreVoucher? voucher, String? error})> createStoreVoucher({
    required StoreMovementType type,
    required List<({
      String materialId,
      String? variantId,
      double qty,
      String? unit,
      double? factorOverride,
    })> lines,
    String partyLabel = '',
    String note = '',
    DateTime? date,
  }) async {
    final s = strings;
    final cleanLines = lines.where((l) => l.qty.abs() > 0.0001).toList();
    if (cleanLines.isEmpty) {
      return (voucher: null, error: s.storeAddOneLineError);
    }

    // Track per (materialId, variantId) delta in base units so multiple lines
    // targeting the same material/variant aggregate cleanly for validation.
    final deltaByKey = <String, double>{};
    final voucherItems = <StoreVoucherItem>[];

    for (final line in cleanLines) {
      final mat = materialById(line.materialId);
      if (mat == null) continue;

      final variant = mat.hasVariants
          ? (mat.variantById(line.variantId) ?? mat.variants.first)
          : null;
      final resolvedUnit = mat.resolveUnitName(line.unit);
      final defaultFactor = mat.factorForUnit(resolvedUnit, variant: variant);
      final factor = (resolvedUnit.toLowerCase() != mat.unit.toLowerCase() &&
              line.factorOverride != null &&
              line.factorOverride! > 0)
          ? line.factorOverride!
          : defaultFactor;

      final signedEnteredQty = type == StoreMovementType.stockIn
          ? line.qty.abs()
          : type == StoreMovementType.stockOut
              ? -line.qty.abs()
              : line.qty;
      final baseDelta = signedEnteredQty * factor;

      final key = '${mat.id}::${variant?.id ?? ''}';
      deltaByKey[key] = (deltaByKey[key] ?? 0) + baseDelta;

      voucherItems.add(StoreVoucherItem(
        materialId: mat.id,
        materialName: mat.name,
        variantId: variant?.id ?? '',
        variantLabel: variant?.label ?? '',
        unit: mat.unit,
        enteredUnit: resolvedUnit,
        enteredQty: signedEnteredQty,
        qtyDelta: baseDelta,
      ));
    }

    if (voucherItems.isEmpty) {
      return (voucher: null, error: s.storeAddOneLineError);
    }

    // Validate OUT totals against available base-unit stock
    if (type == StoreMovementType.stockOut) {
      for (final entry in deltaByKey.entries) {
        final parts = entry.key.split('::');
        final matId = parts[0];
        final varId = parts.length > 1 ? parts[1] : '';
        final mat = materialById(matId);
        if (mat == null) continue;
        final avail = mat.qtyFor(variantId: varId);
        if (avail + entry.value < -0.001) {
          final vLabel = varId.isNotEmpty
              ? ' (${mat.variantById(varId)?.label ?? ''})'
              : '';
          return (
            voucher: null,
            error: s.storeNotEnoughStock(
              '${mat.name}$vLabel',
              mat.formatStock(avail, variantId: varId),
            ),
          );
        }
      }
    }

    final draft = StoreVoucher(
      id: _nextId('vch'),
      voucherNo: _nextVoucherNo(type),
      type: type,
      partyLabel: partyLabel.trim(),
      note: note.trim(),
      date: date ?? DateTime.now(),
      items: voucherItems,
    );

    StoreVoucher saved = draft;
    if (isCloudSignedIn) {
      try {
        final cloudId =
            await SupabaseService.insertStoreVoucher(_businessId!, draft);
        saved = StoreVoucher(
          id: cloudId,
          voucherNo: draft.voucherNo,
          type: draft.type,
          partyLabel: draft.partyLabel,
          note: draft.note,
          date: draft.date,
          items: draft.items,
        );
      } catch (e) {
        return (voucher: null, error: e.toString());
      }
    }

    // Apply stock deltas (supporting both flat materials & variant materials)
    final touchedMaterials = <String>{};
    for (final item in saved.items) {
      final idx = _storeMaterials.indexWhere((m) => m.id == item.materialId);
      if (idx == -1) continue;
      final mat = _storeMaterials[idx];
      if (mat.hasVariants && item.variantId.isNotEmpty) {
        final updatedVariants = mat.variants.map((v) {
          if (v.id != item.variantId) return v;
          final next = v.currentQty + item.qtyDelta;
          return v.copyWith(
            currentQty: next.abs() < 0.001 ? 0 : (next < 0 ? 0 : next),
          );
        }).toList();
        _storeMaterials[idx] = mat.copyWith(
          variants: updatedVariants,
          currentQty: updatedVariants.fold<double>(0, (s, v) => s + v.currentQty),
        );
      } else {
        final next = mat.currentQty + item.qtyDelta;
        _storeMaterials[idx] = mat.copyWith(
          currentQty: next.abs() < 0.001 ? 0 : (next < 0 ? 0 : next),
        );
      }
      touchedMaterials.add(mat.id);
    }

    if (isCloudSignedIn) {
      for (final id in touchedMaterials) {
        final mat = materialById(id);
        if (mat != null) {
          await SupabaseService.updateStoreMaterial(mat);
        }
      }
    }

    _storeVouchers.insert(0, saved);
    notifyListeners();
    await _persist();
    return (voucher: saved, error: null);
  }

  /// Reverses and deletes a store voucher, restoring every affected material/variant qty.
  Future<String?> deleteStoreVoucher(String voucherId) async {
    final idx = _storeVouchers.indexWhere((v) => v.id == voucherId);
    if (idx == -1) return null;
    final voucher = _storeVouchers[idx];

    if (isCloudSignedIn) {
      try {
        await SupabaseService.deleteStoreVoucher(voucherId);
      } catch (e) {
        return e.toString();
      }
    }

    final touchedMaterials = <String>{};
    for (final item in voucher.items) {
      final mIdx = _storeMaterials.indexWhere((m) => m.id == item.materialId);
      if (mIdx == -1) continue;
      final mat = _storeMaterials[mIdx];
      if (mat.hasVariants && item.variantId.isNotEmpty) {
        final updatedVariants = mat.variants.map((v) {
          if (v.id != item.variantId) return v;
          final restored = v.currentQty - item.qtyDelta;
          return v.copyWith(currentQty: restored < 0 ? 0 : restored);
        }).toList();
        _storeMaterials[mIdx] = mat.copyWith(
          variants: updatedVariants,
          currentQty: updatedVariants.fold<double>(0, (s, v) => s + v.currentQty),
        );
      } else {
        final restoredQty = mat.currentQty - item.qtyDelta;
        _storeMaterials[mIdx] = mat.copyWith(
          currentQty: restoredQty < 0 ? 0 : restoredQty,
        );
      }
      touchedMaterials.add(mat.id);
    }

    if (isCloudSignedIn) {
      for (final id in touchedMaterials) {
        final mat = materialById(id);
        if (mat != null) {
          await SupabaseService.updateStoreMaterial(mat);
        }
      }
    }

    _storeVouchers.removeAt(idx);
    notifyListeners();
    await _persist();
    return null;
  }
}
