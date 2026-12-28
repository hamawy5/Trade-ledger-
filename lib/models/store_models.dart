enum StoreMovementType {
  /// New materials entering the store (+qty).
  stockIn,

  /// Materials exiting the store to shop/customer (-qty).
  stockOut,

  /// Manual recount, damage, or return adjustment (+/-qty).
  adjustment,
}

/// Optional size/weight variant under a single parent material
/// (e.g. "Lead Roll" → "150g", "200g", "250g").
class StoreVariant {
  const StoreVariant({
    required this.id,
    required this.label,
    this.currentQty = 0,
    this.lowStockThreshold = 5,
  });

  final String id;
  final String label;
  final double currentQty;
  final double lowStockThreshold;

  bool get isFinished => currentQty <= 0.001;
  bool get isLowStock => !isFinished && currentQty <= lowStockThreshold;
  bool get isInStock => currentQty > lowStockThreshold;

  StoreVariant copyWith({
    String? label,
    double? currentQty,
    double? lowStockThreshold,
  }) {
    return StoreVariant(
      id: id,
      label: label ?? this.label,
      currentQty: currentQty ?? this.currentQty,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'currentQty': currentQty,
        'lowStockThreshold': lowStockThreshold,
      };

  factory StoreVariant.fromJson(Map<String, dynamic> json) => StoreVariant(
        id: json['id'] as String? ??
            'var_${DateTime.now().microsecondsSinceEpoch}',
        label: json['label'] as String? ?? '',
        currentQty: (json['currentQty'] as num?)?.toDouble() ?? 0,
        lowStockThreshold:
            (json['lowStockThreshold'] as num?)?.toDouble() ?? 5,
      );
}

class StoreMaterial {
  const StoreMaterial({
    required this.id,
    required this.name,
    this.category = '',
    this.unit = 'pcs',
    this.packUnit = '',
    this.unitsPerPack = 1,
    this.lowStockThreshold = 5,
    this.currentQty = 0,
    this.variants = const [],
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String name;
  final String category;

  /// Base (smallest) unit stored internally (e.g. "pcs", "kg", "m").
  final String unit;

  /// Optional bulk/pack unit (e.g. "carton", "box", "bundle").
  final String packUnit;

  /// Number of base units in 1 pack (e.g. 24 means 1 carton = 24 pcs).
  final double unitsPerPack;

  final double lowStockThreshold;
  final double currentQty;

  /// Optional size/weight variants grouped under this single material.
  final List<StoreVariant> variants;
  final String notes;
  final DateTime createdAt;

  bool get hasPackUnit => packUnit.trim().isNotEmpty && unitsPerPack > 1;
  bool get hasVariants => variants.isNotEmpty;

  /// Total quantity in base units (sums variants when present).
  double get effectiveQty => hasVariants
      ? variants.fold<double>(0, (sum, v) => sum + v.currentQty)
      : currentQty;

  bool get isFinished => hasVariants
      ? variants.every((v) => v.isFinished)
      : currentQty <= 0.001;

  bool get isLowStock => hasVariants
      ? !isFinished && variants.any((v) => v.isLowStock || v.isFinished)
      : (!isFinished && currentQty <= lowStockThreshold);

  bool get isInStock => !isFinished && !isLowStock;

  StoreVariant? variantById(String? variantId) {
    if (variantId == null || variantId.isEmpty) return null;
    for (final v in variants) {
      if (v.id == variantId) return v;
    }
    return null;
  }

  double qtyFor({String? variantId}) {
    if (hasVariants) {
      return variantById(variantId)?.currentQty ?? 0;
    }
    return currentQty;
  }

  /// Formats a base-unit quantity nicely, breaking into `packUnit + baseUnit`
  /// when a pack conversion is configured (e.g. `1 carton + 4 pcs`).
  String formatStock(double baseQty) {
    if (!hasPackUnit) {
      return '${formatQty(baseQty)} $unit';
    }
    final isNeg = baseQty < -0.001;
    final absQty = baseQty.abs();
    final packs = (absQty + 0.0001) ~/ unitsPerPack;
    final rem = absQty - (packs * unitsPerPack);
    final sign = isNeg ? '−' : '';
    if (packs <= 0) {
      return '$sign${formatQty(absQty)} $unit';
    }
    if (rem.abs() < 0.001) {
      return '$sign$packs $packUnit';
    }
    return '$sign$packs $packUnit + ${formatQty(rem)} $unit';
  }

  String toBaseUnitsLabel(double baseQty) =>
      hasPackUnit ? '${formatStock(baseQty)} (${formatQty(baseQty)} $unit)' : '${formatQty(baseQty)} $unit';

  StoreMaterial copyWith({
    String? name,
    String? category,
    String? unit,
    String? packUnit,
    double? unitsPerPack,
    double? lowStockThreshold,
    double? currentQty,
    List<StoreVariant>? variants,
    String? notes,
  }) {
    return StoreMaterial(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      unit: unit ?? this.unit,
      packUnit: packUnit ?? this.packUnit,
      unitsPerPack: unitsPerPack ?? this.unitsPerPack,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      currentQty: currentQty ?? this.currentQty,
      variants: variants ?? this.variants,
      notes: notes ?? this.notes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'unit': unit,
        'packUnit': packUnit,
        'unitsPerPack': unitsPerPack,
        'lowStockThreshold': lowStockThreshold,
        'currentQty': effectiveQty,
        'variants': variants.map((v) => v.toJson()).toList(),
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
      };

  factory StoreMaterial.fromJson(Map<String, dynamic> json) => StoreMaterial(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        category: json['category'] as String? ?? '',
        unit: json['unit'] as String? ?? 'pcs',
        packUnit: json['packUnit'] as String? ?? '',
        unitsPerPack: (json['unitsPerPack'] as num?)?.toDouble() ?? 1,
        lowStockThreshold:
            (json['lowStockThreshold'] as num?)?.toDouble() ?? 5,
        currentQty: (json['currentQty'] as num?)?.toDouble() ?? 0,
        variants: (json['variants'] as List<dynamic>? ?? [])
            .map((e) => StoreVariant.fromJson(e as Map<String, dynamic>))
            .toList(),
        notes: json['notes'] as String? ?? '',
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
      );
}

class StoreVoucherItem {
  const StoreVoucherItem({
    required this.materialId,
    required this.materialName,
    this.variantId = '',
    this.variantLabel = '',
    required this.unit,
    this.enteredUnit = '',
    this.enteredQty = 0,
    required this.qtyDelta,
  });

  final String materialId;
  final String materialName;
  final String variantId;
  final String variantLabel;

  /// Base unit of the material.
  final String unit;

  /// Actual unit the user chose on the voucher (e.g. "carton" or "pcs").
  final String enteredUnit;
  final double enteredQty;

  /// Signed change to store stock in **base units**: +qty for IN, -qty for OUT.
  final double qtyDelta;

  double get absQty => qtyDelta.abs();

  String get displayName =>
      variantLabel.isNotEmpty ? '$materialName ($variantLabel)' : materialName;

  /// Shows e.g. `+1 carton (+24 pcs)` or `−5 pcs`.
  String formatMovementQty() {
    final sign = qtyDelta >= 0 ? '+' : '−';
    final baseText = '$sign${formatQty(qtyDelta.abs())} $unit';
    if (enteredUnit.isNotEmpty &&
        enteredUnit != unit &&
        enteredQty.abs() > 0.001) {
      return '$sign${formatQty(enteredQty.abs())} $enteredUnit ($baseText)';
    }
    return baseText;
  }

  Map<String, dynamic> toJson() => {
        'materialId': materialId,
        'materialName': materialName,
        'variantId': variantId,
        'variantLabel': variantLabel,
        'unit': unit,
        'enteredUnit': enteredUnit,
        'enteredQty': enteredQty,
        'qtyDelta': qtyDelta,
      };

  factory StoreVoucherItem.fromJson(Map<String, dynamic> json) =>
      StoreVoucherItem(
        materialId: json['materialId'] as String? ?? '',
        materialName: json['materialName'] as String? ?? '',
        variantId: json['variantId'] as String? ?? '',
        variantLabel: json['variantLabel'] as String? ?? '',
        unit: json['unit'] as String? ?? 'pcs',
        enteredUnit: json['enteredUnit'] as String? ?? '',
        enteredQty: (json['enteredQty'] as num?)?.toDouble() ?? 0,
        qtyDelta: (json['qtyDelta'] as num?)?.toDouble() ?? 0,
      );
}

class StoreVoucher {
  const StoreVoucher({
    required this.id,
    required this.voucherNo,
    required this.type,
    this.partyLabel = '',
    this.note = '',
    required this.date,
    required this.items,
  });

  final String id;
  final String voucherNo;
  final StoreMovementType type;

  /// Optional label (e.g. "From Haji Ahmed", "Truck 12", or default "To Shop" on OUT).
  final String partyLabel;
  final String note;
  final DateTime date;
  final List<StoreVoucherItem> items;

  double get totalAbsQty => items.fold(0, (sum, i) => sum + i.absQty);
  int get itemCount => items.length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'voucherNo': voucherNo,
        'type': type.name,
        'partyLabel': partyLabel,
        'note': note,
        'date': date.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory StoreVoucher.fromJson(Map<String, dynamic> json) => StoreVoucher(
        id: json['id'] as String,
        voucherNo: json['voucherNo'] as String? ?? '',
        type: StoreMovementType.values.firstWhere(
          (t) => t.name == (json['type'] as String?),
          orElse: () => StoreMovementType.stockIn,
        ),
        partyLabel: json['partyLabel'] as String? ?? '',
        note: json['note'] as String? ?? '',
        date: json['date'] != null
            ? DateTime.parse(json['date'] as String)
            : DateTime.now(),
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => StoreVoucherItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MaterialMovementStat {
  const MaterialMovementStat({
    required this.material,
    required this.totalIn,
    required this.totalOut,
    required this.voucherCount,
  });

  final StoreMaterial material;
  final double totalIn;
  final double totalOut;
  final int voucherCount;
}

/// Formats numeric quantities cleanly without trailing `.00` for whole numbers.
String formatQty(double qty) {
  final rounded = qty.roundToDouble();
  if ((qty - rounded).abs() < 0.001) {
    return rounded.toInt().toString();
  }
  return qty
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
