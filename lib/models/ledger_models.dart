import 'dart:convert';

import 'approval_models.dart';
import 'store_models.dart';

enum AppLanguage { en, am }

enum ContactRole { customer, importer, both }

enum LedgerEntryType {
  /// Goods received from an importer on credit (increases Importer Payable).
  importerIntake,

  /// Goods sold to a customer on credit (increases Customer Receivable).
  customerSale,
}

enum PaymentType {
  /// Customer transfers money straight to the importer (pass-through).
  directToImporter,

  /// Customer pays the trader directly (increases Cash-on-Hand).
  customerToTrader,

  /// Trader pays the importer directly (decreases Cash-on-Hand).
  traderToImporter,
}

enum PaymentChannel { cbe, telebirr, awash, abyssinia, cash, other }

enum VerificationStatus { pending, confirmed, disputed }

class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.role,
    required this.phone,
    this.address = '',
    this.creditLimit = 0,
    this.bankInfo = '',
    this.extraAccounts = const [],
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String name;
  final ContactRole role;
  final String phone;
  final String address;
  final double creditLimit;
  final String bankInfo;

  /// Extra bank/Telebirr accounts (for importers with multiple accounts under
  /// different names) or friend/payer aliases (for customers who pay via others).
  final List<BusinessAccount> extraAccounts;
  final String notes;
  final DateTime createdAt;

  bool get isCustomer => role == ContactRole.customer || role == ContactRole.both;
  bool get isImporter => role == ContactRole.importer || role == ContactRole.both;

  Contact copyWith({
    String? name,
    ContactRole? role,
    String? phone,
    String? address,
    double? creditLimit,
    String? bankInfo,
    List<BusinessAccount>? extraAccounts,
    String? notes,
  }) {
    return Contact(
      id: id,
      name: name ?? this.name,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      creditLimit: creditLimit ?? this.creditLimit,
      bankInfo: bankInfo ?? this.bankInfo,
      extraAccounts: extraAccounts ?? this.extraAccounts,
      notes: notes ?? this.notes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role.name,
        'phone': phone,
        'address': address,
        'creditLimit': creditLimit,
        'bankInfo': bankInfo,
        'extraAccounts': extraAccounts.map((a) => a.toJson()).toList(),
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Contact.fromJson(Map<String, dynamic> json) => Contact(
        id: json['id'] as String,
        name: json['name'] as String,
        role: ContactRole.values.byName(json['role'] as String),
        phone: json['phone'] as String? ?? '',
        address: json['address'] as String? ?? '',
        creditLimit: (json['creditLimit'] as num?)?.toDouble() ?? 0,
        bankInfo: json['bankInfo'] as String? ?? '',
        extraAccounts: (json['extraAccounts'] as List<dynamic>? ?? [])
            .map((e) => BusinessAccount.fromJson(e as Map<String, dynamic>))
            .toList(),
        notes: json['notes'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.type,
    required this.contactId,
    this.linkedImporterId,
    required this.itemSummary,
    required this.amount,
    required this.issueDate,
    required this.dueDate,
    this.note = '',
  });

  final String id;
  final LedgerEntryType type;
  final String contactId;

  /// Optional importer associated with a credit sale (defaults pass-throughs).
  final String? linkedImporterId;
  final String itemSummary;
  final double amount;
  final DateTime issueDate;
  final DateTime dueDate;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'contactId': contactId,
        'linkedImporterId': linkedImporterId,
        'itemSummary': itemSummary,
        'amount': amount,
        'issueDate': issueDate.toIso8601String(),
        'dueDate': dueDate.toIso8601String(),
        'note': note,
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> json) => LedgerEntry(
        id: json['id'] as String,
        type: LedgerEntryType.values.byName(json['type'] as String),
        contactId: json['contactId'] as String,
        linkedImporterId: json['linkedImporterId'] as String?,
        itemSummary: json['itemSummary'] as String? ?? '',
        amount: (json['amount'] as num).toDouble(),
        issueDate: DateTime.parse(json['issueDate'] as String),
        dueDate: DateTime.parse(json['dueDate'] as String),
        note: json['note'] as String? ?? '',
      );
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.type,
    required this.amount,
    this.customerId,
    this.importerId,
    required this.channel,
    this.referenceNo = '',
    this.senderName = '',
    this.receiverName = '',
    this.receiverAccount = '',
    this.source = 'app',
    required this.verificationStatus,
    required this.date,
    this.note = '',
  });

  final String id;
  final PaymentType type;
  final double amount;
  final String? customerId;
  final String? importerId;
  final PaymentChannel channel;
  final String referenceNo;
  final String senderName;
  final String receiverName;
  final String receiverAccount;
  final String source;
  final VerificationStatus verificationStatus;
  final DateTime date;
  final String note;

  bool get isFromTelegram => source == 'telegram';

  PaymentRecord copyWith({
    VerificationStatus? verificationStatus,
    String? referenceNo,
    String? note,
  }) {
    return PaymentRecord(
      id: id,
      type: type,
      amount: amount,
      customerId: customerId,
      importerId: importerId,
      channel: channel,
      referenceNo: referenceNo ?? this.referenceNo,
      senderName: senderName,
      receiverName: receiverName,
      receiverAccount: receiverAccount,
      source: source,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      date: date,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'customerId': customerId,
        'importerId': importerId,
        'channel': channel.name,
        'referenceNo': referenceNo,
        'senderName': senderName,
        'receiverName': receiverName,
        'receiverAccount': receiverAccount,
        'source': source,
        'verificationStatus': verificationStatus.name,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory PaymentRecord.fromJson(Map<String, dynamic> json) => PaymentRecord(
        id: json['id'] as String,
        type: PaymentType.values.byName(json['type'] as String),
        amount: (json['amount'] as num).toDouble(),
        customerId: json['customerId'] as String?,
        importerId: json['importerId'] as String?,
        channel: PaymentChannel.values.byName(json['channel'] as String),
        referenceNo: json['referenceNo'] as String? ?? '',
        senderName: json['senderName'] as String? ?? '',
        receiverName: json['receiverName'] as String? ?? '',
        receiverAccount: json['receiverAccount'] as String? ?? '',
        source: json['source'] as String? ?? 'app',
        verificationStatus: VerificationStatus.values
            .byName(json['verificationStatus'] as String),
        date: DateTime.parse(json['date'] as String),
        note: json['note'] as String? ?? '',
      );
}

class BusinessAccount {
  const BusinessAccount({
    required this.id,
    required this.label,
    required this.channel,
    required this.accountNumber,
    this.holderName = '',
  });

  final String id;
  final String label;
  final PaymentChannel channel;
  final String accountNumber;
  final String holderName;

  BusinessAccount copyWith({
    String? label,
    PaymentChannel? channel,
    String? accountNumber,
    String? holderName,
  }) {
    return BusinessAccount(
      id: id,
      label: label ?? this.label,
      channel: channel ?? this.channel,
      accountNumber: accountNumber ?? this.accountNumber,
      holderName: holderName ?? this.holderName,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'channel': channel.name,
        'accountNumber': accountNumber,
        'holderName': holderName,
      };

  factory BusinessAccount.fromJson(Map<String, dynamic> json) =>
      BusinessAccount(
        id: json['id'] as String? ??
            'acc_${DateTime.now().microsecondsSinceEpoch}',
        label: json['label'] as String? ?? '',
        channel: PaymentChannel.values.firstWhere(
          (c) => c.name == (json['channel'] as String?),
          orElse: () => PaymentChannel.other,
        ),
        accountNumber: json['accountNumber'] as String? ?? '',
        holderName: json['holderName'] as String? ?? '',
      );
}

class BusinessSettings {
  const BusinessSettings({
    this.businessName = 'TradeLedger',
    this.language = AppLanguage.en,
    this.defaultCreditDays = 14,
    this.openingCash = 0,
    this.defaultEmployeeApprovalLimit = 20000,
    this.ownAccounts = const [],
    this.inviteCode = '',
  });

  final String businessName;
  final AppLanguage language;
  final int defaultCreditDays;
  final double openingCash;
  final double defaultEmployeeApprovalLimit;
  final List<BusinessAccount> ownAccounts;
  final String inviteCode;

  BusinessSettings copyWith({
    String? businessName,
    AppLanguage? language,
    int? defaultCreditDays,
    double? openingCash,
    double? defaultEmployeeApprovalLimit,
    List<BusinessAccount>? ownAccounts,
    String? inviteCode,
  }) {
    return BusinessSettings(
      businessName: businessName ?? this.businessName,
      language: language ?? this.language,
      defaultCreditDays: defaultCreditDays ?? this.defaultCreditDays,
      openingCash: openingCash ?? this.openingCash,
      defaultEmployeeApprovalLimit:
          defaultEmployeeApprovalLimit ?? this.defaultEmployeeApprovalLimit,
      ownAccounts: ownAccounts ?? this.ownAccounts,
      inviteCode: inviteCode ?? this.inviteCode,
    );
  }

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'language': language.name,
        'defaultCreditDays': defaultCreditDays,
        'openingCash': openingCash,
        'defaultEmployeeApprovalLimit': defaultEmployeeApprovalLimit,
        'ownAccounts': ownAccounts.map((a) => a.toJson()).toList(),
        'inviteCode': inviteCode,
      };

  factory BusinessSettings.fromJson(Map<String, dynamic> json) =>
      BusinessSettings(
        businessName: json['businessName'] as String? ?? 'TradeLedger',
        language: AppLanguage.values
            .byName(json['language'] as String? ?? AppLanguage.en.name),
        defaultCreditDays: (json['defaultCreditDays'] as num?)?.toInt() ?? 14,
        openingCash: (json['openingCash'] as num?)?.toDouble() ?? 0,
        defaultEmployeeApprovalLimit:
            (json['defaultEmployeeApprovalLimit'] as num?)?.toDouble() ?? 20000,
        ownAccounts: (json['ownAccounts'] as List<dynamic>? ?? [])
            .map((e) => BusinessAccount.fromJson(e as Map<String, dynamic>))
            .toList(),
        inviteCode: json['inviteCode'] as String? ?? '',
      );
}

class LedgerSnapshot {
  const LedgerSnapshot({
    required this.contacts,
    required this.entries,
    required this.payments,
    required this.settings,
    this.teamMembers = const [],
    this.activeMemberId,
    this.receiptSubmissions = const [],
    this.storeMaterials = const [],
    this.storeVouchers = const [],
  });

  final List<Contact> contacts;
  final List<LedgerEntry> entries;
  final List<PaymentRecord> payments;
  final BusinessSettings settings;
  final List<TeamMember> teamMembers;
  final String? activeMemberId;
  final List<ReceiptSubmission> receiptSubmissions;
  final List<StoreMaterial> storeMaterials;
  final List<StoreVoucher> storeVouchers;

  Map<String, dynamic> toJson() => {
        'version': 3,
        'contacts': contacts.map((e) => e.toJson()).toList(),
        'entries': entries.map((e) => e.toJson()).toList(),
        'payments': payments.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
        'teamMembers': teamMembers.map((e) => e.toJson()).toList(),
        'activeMemberId': activeMemberId,
        'receiptSubmissions':
            receiptSubmissions.map((e) => e.toJson()).toList(),
        'storeMaterials': storeMaterials.map((e) => e.toJson()).toList(),
        'storeVouchers': storeVouchers.map((e) => e.toJson()).toList(),
      };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory LedgerSnapshot.fromJson(Map<String, dynamic> json) => LedgerSnapshot(
        contacts: (json['contacts'] as List<dynamic>? ?? [])
            .map((e) => Contact.fromJson(e as Map<String, dynamic>))
            .toList(),
        entries: (json['entries'] as List<dynamic>? ?? [])
            .map((e) => LedgerEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
        payments: (json['payments'] as List<dynamic>? ?? [])
            .map((e) => PaymentRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
        settings: json['settings'] != null
            ? BusinessSettings.fromJson(
                json['settings'] as Map<String, dynamic>)
            : const BusinessSettings(),
        teamMembers: (json['teamMembers'] as List<dynamic>? ?? [])
            .map((e) => TeamMember.fromJson(e as Map<String, dynamic>))
            .toList(),
        activeMemberId: json['activeMemberId'] as String?,
        receiptSubmissions: (json['receiptSubmissions'] as List<dynamic>? ?? [])
            .map((e) => ReceiptSubmission.fromJson(e as Map<String, dynamic>))
            .toList(),
        storeMaterials: (json['storeMaterials'] as List<dynamic>? ?? [])
            .map((e) => StoreMaterial.fromJson(e as Map<String, dynamic>))
            .toList(),
        storeVouchers: (json['storeVouchers'] as List<dynamic>? ?? [])
            .map((e) => StoreVoucher.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Computed summary for one contact's receivable or payable side.
class ContactBalance {
  const ContactBalance({
    required this.contact,
    required this.totalCharged,
    required this.confirmedPaid,
    required this.pendingPassThrough,
    required this.disputedPassThrough,
    required this.overdueAmount,
    required this.maxDaysOverdue,
    required this.nextDueDate,
    required this.entryCount,
  });

  final Contact contact;
  final double totalCharged;
  final double confirmedPaid;
  final double pendingPassThrough;
  final double disputedPassThrough;
  final double overdueAmount;
  final int maxDaysOverdue;
  final DateTime? nextDueDate;
  final int entryCount;

  double get balance {
    final val = totalCharged - confirmedPaid;
    return val.abs() < 0.01 ? 0 : val;
  }

  /// Expected balance once all pending direct-to-importer transfers confirm.
  double get projectedBalance {
    final val = balance - pendingPassThrough;
    return val.abs() < 0.01 ? 0 : val;
  }

  bool get isSettled => balance <= 0 && totalCharged > 0;
  bool get isOverdue => overdueAmount > 0.01;
}

class TimelineItem {
  const TimelineItem({
    required this.date,
    required this.id,
    this.entry,
    this.payment,
  });

  final DateTime date;
  final String id;
  final LedgerEntry? entry;
  final PaymentRecord? payment;

  bool get isEntry => entry != null;
}
