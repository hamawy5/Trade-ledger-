import 'ledger_models.dart';

enum UserRole { admin, employee }

enum ReceiptStatus { pendingReview, approved, rejected }

class TeamMember {
  const TeamMember({
    required this.id,
    required this.fullName,
    required this.role,
    this.approvalLimitEtb,
    this.telegramUserId,
    this.language = AppLanguage.en,
    this.isActive = true,
  });

  final String id;
  final String fullName;
  final UserRole role;

  /// Null means "use business default" for employees; ignored for admins.
  final double? approvalLimitEtb;
  final int? telegramUserId;
  final AppLanguage language;
  final bool isActive;

  bool get isAdmin => role == UserRole.admin;

  double effectiveLimit(double defaultEmployeeLimit) =>
      isAdmin ? double.infinity : (approvalLimitEtb ?? defaultEmployeeLimit);

  TeamMember copyWith({
    String? fullName,
    UserRole? role,
    double? approvalLimitEtb,
    bool clearCustomLimit = false,
    int? telegramUserId,
    bool clearTelegramId = false,
    AppLanguage? language,
    bool? isActive,
  }) {
    return TeamMember(
      id: id,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      approvalLimitEtb:
          clearCustomLimit ? null : (approvalLimitEtb ?? this.approvalLimitEtb),
      telegramUserId:
          clearTelegramId ? null : (telegramUserId ?? this.telegramUserId),
      language: language ?? this.language,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'role': role.name,
        'approvalLimitEtb': approvalLimitEtb,
        'telegramUserId': telegramUserId,
        'language': language.name,
        'isActive': isActive,
      };

  factory TeamMember.fromJson(Map<String, dynamic> json) => TeamMember(
        id: json['id'] as String,
        fullName: json['fullName'] as String? ?? 'Member',
        role: json['role'] == 'admin' ? UserRole.admin : UserRole.employee,
        approvalLimitEtb: (json['approvalLimitEtb'] as num?)?.toDouble(),
        telegramUserId: (json['telegramUserId'] as num?)?.toInt(),
        language: json['language'] == 'am' ? AppLanguage.am : AppLanguage.en,
        isActive: json['isActive'] as bool? ?? true,
      );
}

class ReceiptSubmission {
  const ReceiptSubmission({
    required this.id,
    required this.senderName,
    this.senderAccount = '',
    required this.receiverName,
    required this.receiverAccount,
    required this.amount,
    this.feeAmount = 0,
    required this.paidAt,
    required this.channel,
    required this.referenceNo,
    this.note = '',
    required this.suggestedPaymentType,
    this.matchedCustomerId,
    this.matchedImporterId,
    this.riskFlags = const [],
    this.confidence = 0.9,
    this.status = ReceiptStatus.pendingReview,
    this.submittedByName = 'Telegram Bot',
    this.reviewedByName,
    this.reviewedAt,
    this.imagePath,
    this.createdPaymentId,
    required this.createdAt,
  });

  final String id;
  final String senderName;
  final String senderAccount;
  final String receiverName;
  final String receiverAccount;
  final double amount;
  final double feeAmount;
  final DateTime paidAt;
  final PaymentChannel channel;
  final String referenceNo;
  final String note;
  final PaymentType suggestedPaymentType;
  final String? matchedCustomerId;
  final String? matchedImporterId;
  final List<String> riskFlags;
  final double confidence;
  final ReceiptStatus status;
  final String submittedByName;
  final String? reviewedByName;
  final DateTime? reviewedAt;
  final String? imagePath;
  final String? createdPaymentId;
  final DateTime createdAt;

  static const Set<String> blockingFlags = {
    'duplicate_ref',
    'duplicate_image',
    'receiver_mismatch',
    'exceeds_limit',
  };

  bool get hasBlockingFlag => riskFlags.any(blockingFlags.contains);

  bool requiresAdminFor(TeamMember actor, double defaultEmployeeLimit) {
    if (actor.isAdmin) return false;
    if (hasBlockingFlag) return true;
    return amount > actor.effectiveLimit(defaultEmployeeLimit);
  }

  ReceiptSubmission copyWith({
    String? senderName,
    String? senderAccount,
    String? receiverName,
    String? receiverAccount,
    double? amount,
    PaymentChannel? channel,
    String? referenceNo,
    String? note,
    PaymentType? suggestedPaymentType,
    ReceiptStatus? status,
    String? reviewedByName,
    DateTime? reviewedAt,
    List<String>? riskFlags,
    String? matchedCustomerId,
    bool clearMatchedCustomer = false,
    String? matchedImporterId,
    bool clearMatchedImporter = false,
    String? createdPaymentId,
    bool clearCreatedPaymentId = false,
  }) {
    return ReceiptSubmission(
      id: id,
      senderName: senderName ?? this.senderName,
      senderAccount: senderAccount ?? this.senderAccount,
      receiverName: receiverName ?? this.receiverName,
      receiverAccount: receiverAccount ?? this.receiverAccount,
      amount: amount ?? this.amount,
      feeAmount: feeAmount,
      paidAt: paidAt,
      channel: channel ?? this.channel,
      referenceNo: referenceNo ?? this.referenceNo,
      note: note ?? this.note,
      suggestedPaymentType: suggestedPaymentType ?? this.suggestedPaymentType,
      matchedCustomerId: clearMatchedCustomer
          ? null
          : (matchedCustomerId ?? this.matchedCustomerId),
      matchedImporterId: clearMatchedImporter
          ? null
          : (matchedImporterId ?? this.matchedImporterId),
      riskFlags: riskFlags ?? this.riskFlags,
      confidence: confidence,
      status: status ?? this.status,
      submittedByName: submittedByName,
      reviewedByName: reviewedByName ?? this.reviewedByName,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      imagePath: imagePath,
      createdPaymentId: clearCreatedPaymentId
          ? null
          : (createdPaymentId ?? this.createdPaymentId),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderName': senderName,
        'senderAccount': senderAccount,
        'receiverName': receiverName,
        'receiverAccount': receiverAccount,
        'amount': amount,
        'feeAmount': feeAmount,
        'paidAt': paidAt.toIso8601String(),
        'channel': channel.name,
        'referenceNo': referenceNo,
        'note': note,
        'suggestedPaymentType': suggestedPaymentType.name,
        'matchedCustomerId': matchedCustomerId,
        'matchedImporterId': matchedImporterId,
        'riskFlags': riskFlags,
        'confidence': confidence,
        'status': status.name,
        'submittedByName': submittedByName,
        'reviewedByName': reviewedByName,
        'reviewedAt': reviewedAt?.toIso8601String(),
        'imagePath': imagePath,
        'createdPaymentId': createdPaymentId,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ReceiptSubmission.fromJson(Map<String, dynamic> json) =>
      ReceiptSubmission(
        id: json['id'] as String,
        senderName: json['senderName'] as String? ?? '',
        senderAccount: json['senderAccount'] as String? ?? '',
        receiverName: json['receiverName'] as String? ?? '',
        receiverAccount: json['receiverAccount'] as String? ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        feeAmount: (json['feeAmount'] as num?)?.toDouble() ?? 0,
        paidAt: json['paidAt'] != null
            ? DateTime.parse(json['paidAt'] as String)
            : DateTime.now(),
        channel: PaymentChannel.values.byName(
          (json['channel'] as String?) ?? PaymentChannel.other.name,
        ),
        referenceNo: json['referenceNo'] as String? ?? '',
        note: json['note'] as String? ?? '',
        suggestedPaymentType: PaymentType.values.byName(
          (json['suggestedPaymentType'] as String?) ??
              PaymentType.directToImporter.name,
        ),
        matchedCustomerId: json['matchedCustomerId'] as String?,
        matchedImporterId: json['matchedImporterId'] as String?,
        riskFlags: (json['riskFlags'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0.9,
        status: ReceiptStatus.values.byName(
          (json['status'] as String?) ?? ReceiptStatus.pendingReview.name,
        ),
        submittedByName: json['submittedByName'] as String? ?? 'Telegram Bot',
        reviewedByName: json['reviewedByName'] as String?,
        reviewedAt: json['reviewedAt'] != null
            ? DateTime.parse(json['reviewedAt'] as String)
            : null,
        imagePath: json['imagePath'] as String?,
        createdPaymentId: json['createdPaymentId'] as String?,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
      );
}
