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
    this.unitsPerPack,
    this.unitsPerMid,
  });

  final String id;
  final String label;
  final double currentQty;
  final double lowStockThreshold;

  /// Optional per-variant outer pack size override (e.g. 500 vs 350 pcs/carton).
  /// When null (or <= 1), inherits parent [StoreMaterial.unitsPerPack].
  final double? unitsPerPack;

  /// Optional per-variant inner pack size override.
  /// When null (or <= 1), inherits parent [StoreMaterial.unitsPerMid].
  final double? unitsPerMid;

  bool get hasCustomPackSize => unitsPerPack != null && unitsPerPack! > 1;
  bool get hasCustomMidSize => unitsPerMid != null && unitsPerMid! > 1;

  bool get isFinished => currentQty <= 0.001;
  bool get isLowStock => !isFinished && currentQty <= lowStockThreshold;
  bool get isInStock => currentQty > lowStockThreshold;

  StoreVariant copyWith({
    String? label,
    double? currentQty,
    double? lowStockThreshold,
    double? unitsPerPack,
    bool clearUnitsPerPack = false,
    double? unitsPerMid,
    bool clearUnitsPerMid = false,
  }) {
    return StoreVariant(
      id: id,
      label: label ?? this.label,
      currentQty: currentQty ?? this.currentQty,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      unitsPerPack:
          clearUnitsPerPack ? null : (unitsPerPack ?? this.unitsPerPack),
      unitsPerMid: clearUnitsPerMid ? null : (unitsPerMid ?? this.unitsPerMid),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'currentQty': currentQty,
        'lowStockThreshold': lowStockThreshold,
        if (hasCustomPackSize) 'unitsPerPack': unitsPerPack,
        if (hasCustomMidSize) 'unitsPerMid': unitsPerMid,
      };

  factory StoreVariant.fromJson(Map<String, dynamic> json) {
    final pack = (json['unitsPerPack'] as num?)?.toDouble();
    final mid = (json['unitsPerMid'] as num?)?.toDouble();
    return StoreVariant(
      id: json['id'] as String? ??
          'var_${DateTime.now().microsecondsSinceEpoch}',
      label: json['label'] as String? ?? '',
      currentQty: (json['currentQty'] as num?)?.toDouble() ?? 0,
      lowStockThreshold: (json['lowStockThreshold'] as num?)?.toDouble() ?? 5,
      unitsPerPack: (pack != null && pack > 1) ? pack : null,
      unitsPerMid: (mid != null && mid > 1) ? mid : null,
    );
  }
}

class StoreUnitOption {
  const StoreUnitOption({
    required this.unit,
    required this.factor,
    required this.label,
  });

  final String unit;
  final double factor;
  final String label;
}

class StoreMaterial {
  const StoreMaterial({
    required this.id,
    required this.name,
    this.category = '',
    this.unit = 'pcs',
    this.midUnit = '',
    this.unitsPerMid = 1,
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

  /// Optional middle/inner pack unit (e.g. "packet", "inner box", "dozen").
  final String midUnit;

  /// Number of base units in 1 middle unit (e.g. 10 means 1 packet = 10 pcs).
  final double unitsPerMid;

  /// Optional bulk/outer pack unit (e.g. "carton", "bag", "box").
  final String packUnit;

  /// Total base units in 1 outer pack (e.g. 40 means 1 carton = 40 pcs;
  /// when midUnit is "packet" with 10 pcs, that means 4 packets per carton).
  final double unitsPerPack;

  final double lowStockThreshold;
  final double currentQty;

  /// Optional size/weight variants grouped under this single material.
  final List<StoreVariant> variants;
  final String notes;
  final DateTime createdAt;

  bool get hasPackUnit =>
      packUnit.trim().isNotEmpty &&
      packUnit.trim().toLowerCase() != unit.trim().toLowerCase() &&
      unitsPerPack > 1;

  bool get hasMidUnit =>
      midUnit.trim().isNotEmpty &&
      midUnit.trim().toLowerCase() != unit.trim().toLowerCase() &&
      midUnit.trim().toLowerCase() != packUnit.trim().toLowerCase() &&
      unitsPerMid > 1 &&
      (!hasPackUnit || unitsPerPack > unitsPerMid);

  bool get hasMultiUnit => hasPackUnit || hasMidUnit;
  bool get hasVariants => variants.isNotEmpty;
  bool get hasCustomVariantPackSizes =>
      variants.any((v) => v.hasCustomPackSize || v.hasCustomMidSize);

  StoreVariant? _resolveVariant(StoreVariant? variant, String? variantId) =>
      variant ?? variantById(variantId);

  double effectiveUnitsPerPack({StoreVariant? variant, String? variantId}) {
    final v = _resolveVariant(variant, variantId);
    if (v != null && v.hasCustomPackSize) return v.unitsPerPack!;
    return unitsPerPack;
  }

  double effectiveUnitsPerMid({StoreVariant? variant, String? variantId}) {
    final v = _resolveVariant(variant, variantId);
    if (v != null && v.hasCustomMidSize) return v.unitsPerMid!;
    return unitsPerMid;
  }

  bool _hasPackFor(StoreVariant? variant, String? variantId) {
    final effPack = effectiveUnitsPerPack(variant: variant, variantId: variantId);
    return packUnit.trim().isNotEmpty &&
        packUnit.trim().toLowerCase() != unit.trim().toLowerCase() &&
        effPack > 1;
  }

  bool _hasMidFor(StoreVariant? variant, String? variantId) {
    final effPack = effectiveUnitsPerPack(variant: variant, variantId: variantId);
    final effMid = effectiveUnitsPerMid(variant: variant, variantId: variantId);
    return midUnit.trim().isNotEmpty &&
        midUnit.trim().toLowerCase() != unit.trim().toLowerCase() &&
        midUnit.trim().toLowerCase() != packUnit.trim().toLowerCase() &&
        effMid > 1 &&
        (!_hasPackFor(variant, variantId) || effPack > effMid);
  }

  bool _hasMultiFor(StoreVariant? variant, String? variantId) =>
      _hasPackFor(variant, variantId) || _hasMidFor(variant, variantId);

  /// Number of middle units inside 1 outer pack (e.g. 4 packets per carton).
  double get midsPerPack =>
      hasPackUnit && hasMidUnit ? unitsPerPack / unitsPerMid : 0;

  double midsPerPackFor({StoreVariant? variant, String? variantId}) {
    if (!_hasPackFor(variant, variantId) || !_hasMidFor(variant, variantId)) {
      return 0;
    }
    return effectiveUnitsPerPack(variant: variant, variantId: variantId) /
        effectiveUnitsPerMid(variant: variant, variantId: variantId);
  }

  /// Total quantity in base units (sums variants when present).
  double get effectiveQty => hasVariants
      ? variants.fold<double>(0, (sum, v) => sum + v.currentQty)
      : currentQty;

  int get inStockVariantCount => variants.where((v) => v.isInStock).length;
  int get lowVariantCount => variants.where((v) => v.isLowStock).length;
  int get finishedVariantCount => variants.where((v) => v.isFinished).length;

  bool get isFinished => hasVariants
      ? variants.every((v) => v.isFinished)
      : currentQty <= 0.001;

  bool get isLowStock => hasVariants
      ? !isFinished && variants.any((v) => v.isLowStock || v.isFinished)
      : (!isFinished && currentQty <= lowStockThreshold);

  bool get isInStock => !isFinished && !isLowStock;

  /// Strictly unique units configured for this material, largest → smallest.
  List<StoreUnitOption> get availableUnits => availableUnitsFor();

  /// Variant-aware unit options (uses variant's custom pack size if set).
  List<StoreUnitOption> availableUnitsFor({
    StoreVariant? variant,
    String? variantId,
  }) {
    final list = <StoreUnitOption>[];
    final seen = <String>{};
    final baseClean = unit.trim().isEmpty ? 'pcs' : unit.trim();
    final hasPack = _hasPackFor(variant, variantId);
    final hasMid = _hasMidFor(variant, variantId);
    final effPack =
        effectiveUnitsPerPack(variant: variant, variantId: variantId);
    final effMid =
        effectiveUnitsPerMid(variant: variant, variantId: variantId);

    if (hasPack) {
      final packClean = packUnit.trim();
      seen.add(packClean.toLowerCase());
      final cleanMidDivision =
          hasMid && _isExactMultiple(effPack, effMid);
      final detail = cleanMidDivision
          ? '$packClean (= ${formatQty(effPack / effMid)} ${midUnit.trim()} = ${formatQty(effPack)} $baseClean)'
          : '$packClean (= ${formatQty(effPack)} $baseClean)';
      list.add(StoreUnitOption(
        unit: packClean,
        factor: effPack,
        label: detail,
      ));
    }

    if (hasMid) {
      final midClean = midUnit.trim();
      if (seen.add(midClean.toLowerCase())) {
        list.add(StoreUnitOption(
          unit: midClean,
          factor: effMid,
          label: '$midClean (= ${formatQty(effMid)} $baseClean)',
        ));
      }
    }

    if (seen.add(baseClean.toLowerCase())) {
      list.add(StoreUnitOption(
        unit: baseClean,
        factor: 1.0,
        label: baseClean,
      ));
    }
    return list;
  }

  double factorForUnit(
    String? chosenUnit, {
    StoreVariant? variant,
    String? variantId,
  }) {
    if (chosenUnit == null || chosenUnit.trim().isEmpty) return 1.0;
    final norm = chosenUnit.trim().toLowerCase();
    for (final opt in availableUnitsFor(variant: variant, variantId: variantId)) {
      if (opt.unit.toLowerCase() == norm) return opt.factor;
    }
    return 1.0;
  }

  String resolveUnitName(String? chosenUnit) {
    if (chosenUnit == null || chosenUnit.trim().isEmpty) {
      return unit.trim().isEmpty ? 'pcs' : unit.trim();
    }
    final norm = chosenUnit.trim().toLowerCase();
    for (final opt in availableUnits) {
      if (opt.unit.toLowerCase() == norm) return opt.unit;
    }
    return unit.trim().isEmpty ? 'pcs' : unit.trim();
  }

  String get conversionFormula => conversionFormulaFor();

  String conversionFormulaFor({StoreVariant? variant, String? variantId}) {
    final baseClean = unit.trim().isEmpty ? 'pcs' : unit.trim();
    final hasPack = _hasPackFor(variant, variantId);
    final hasMid = _hasMidFor(variant, variantId);
    final effPack =
        effectiveUnitsPerPack(variant: variant, variantId: variantId);
    final effMid =
        effectiveUnitsPerMid(variant: variant, variantId: variantId);

    if (hasPack && hasMid && _isExactMultiple(effPack, effMid)) {
      return '1 ${packUnit.trim()} = ${formatQty(effPack / effMid)} ${midUnit.trim()} = ${formatQty(effPack)} $baseClean';
    }
    if (hasPack) {
      return '1 ${packUnit.trim()} = ${formatQty(effPack)} $baseClean';
    }
    if (hasMid) {
      return '1 ${midUnit.trim()} = ${formatQty(effMid)} $baseClean';
    }
    return baseClean;
  }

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

  static bool _isExactMultiple(double value, double step) {
    if (step <= 0) return false;
    final ratio = value / step;
    return (ratio - ratio.roundToDouble()).abs() < 0.001;
  }

  /// Picks the largest configured unit that divides [baseQty] evenly, so Edit
  /// forms show `3 carton` instead of `360 pcs` when the user entered cartons.
  ({double qty, String unit}) bestDisplayUnit(
    double baseQty, {
    StoreVariant? variant,
    String? variantId,
  }) {
    final baseClean = unit.trim().isEmpty ? 'pcs' : unit.trim();
    final hasPack = _hasPackFor(variant, variantId);
    final hasMid = _hasMidFor(variant, variantId);
    final effPack =
        effectiveUnitsPerPack(variant: variant, variantId: variantId);
    final effMid =
        effectiveUnitsPerMid(variant: variant, variantId: variantId);

    if (baseQty.abs() < 0.001) {
      return (qty: 0, unit: hasPack ? packUnit.trim() : baseClean);
    }
    if (hasPack &&
        baseQty.abs() >= effPack - 0.001 &&
        _isExactMultiple(baseQty.abs(), effPack)) {
      return (qty: baseQty / effPack, unit: packUnit.trim());
    }
    if (hasMid &&
        baseQty.abs() >= effMid - 0.001 &&
        _isExactMultiple(baseQty.abs(), effMid)) {
      return (qty: baseQty / effMid, unit: midUnit.trim());
    }
    return (qty: baseQty, unit: baseClean);
  }

  /// Formats a base-unit quantity cleanly across 1, 2, or 3 tiers
  /// (e.g. `5 bag`, `1 carton + 4 pcs`, or `1 carton + 2 packet + 3 pcs`).
  String formatStock(
    double baseQty, {
    StoreVariant? variant,
    String? variantId,
  }) {
    final baseClean = unit.trim().isEmpty ? 'pcs' : unit.trim();
    final hasPack = _hasPackFor(variant, variantId);
    final hasMid = _hasMidFor(variant, variantId);
    final effPack =
        effectiveUnitsPerPack(variant: variant, variantId: variantId);
    final effMid =
        effectiveUnitsPerMid(variant: variant, variantId: variantId);

    if (!hasPack && !hasMid) {
      return '${formatQty(baseQty)} $baseClean';
    }
    final isNeg = baseQty < -0.001;
    var rem = baseQty.abs();
    final parts = <String>[];

    if (hasPack) {
      final packs = (rem + 0.0001) ~/ effPack;
      if (packs > 0) {
        parts.add('$packs ${packUnit.trim()}');
        rem -= packs * effPack;
      }
    }

    if (hasMid) {
      final mids = (rem + 0.0001) ~/ effMid;
      if (mids > 0) {
        parts.add('$mids ${midUnit.trim()}');
        rem -= mids * effMid;
      }
    }

    if (rem.abs() >= 0.001 || parts.isEmpty) {
      final cleaned = rem.abs() < 0.001 ? 0.0 : rem;
      parts.add('${formatQty(cleaned)} $baseClean');
    }

    final sign = isNeg ? '−' : '';
    return '$sign${parts.join(' + ')}';
  }

  /// Clear secondary conversion equation requested by user:
  /// e.g. `5 bag = 500 pcs`, `2 carton = 8 packet = 80 pcs`, or `= 28 pcs`.
  String formatConversionLine(
    double baseQty, {
    StoreVariant? variant,
    String? variantId,
  }) {
    if (!_hasMultiFor(variant, variantId)) return '';
    final baseClean = unit.trim().isEmpty ? 'pcs' : unit.trim();
    final absQty = baseQty.abs();
    final hasPack = _hasPackFor(variant, variantId);
    final hasMid = _hasMidFor(variant, variantId);
    final effPack =
        effectiveUnitsPerPack(variant: variant, variantId: variantId);
    final effMid =
        effectiveUnitsPerMid(variant: variant, variantId: variantId);
    final formula = conversionFormulaFor(variant: variant, variantId: variantId);

    if (hasPack && hasMid && _isExactMultiple(effPack, effMid)) {
      if (absQty >= effPack - 0.001 && _isExactMultiple(absQty, effPack)) {
        final packs = (absQty + 0.0001) ~/ effPack;
        final totalMids = packs * (effPack / effMid);
        return '$packs ${packUnit.trim()} = ${formatQty(totalMids)} ${midUnit.trim()} = ${formatQty(absQty)} $baseClean';
      }
      if (absQty >= effMid - 0.001) {
        return '= ${formatQty(absQty)} $baseClean';
      }
      return formula;
    }

    if (hasPack) {
      if (absQty >= effPack - 0.001 && _isExactMultiple(absQty, effPack)) {
        final packs = (absQty + 0.0001) ~/ effPack;
        return '$packs ${packUnit.trim()} = ${formatQty(absQty)} $baseClean';
      }
      if (absQty >= effPack - 0.001) {
        return '= ${formatQty(absQty)} $baseClean';
      }
      return formula;
    }

    if (hasMid) {
      if (absQty >= effMid - 0.001 && _isExactMultiple(absQty, effMid)) {
        final mids = (absQty + 0.0001) ~/ effMid;
        return '$mids ${midUnit.trim()} = ${formatQty(absQty)} $baseClean';
      }
      if (absQty >= effMid - 0.001) {
        return '= ${formatQty(absQty)} $baseClean';
      }
      return formula;
    }
    return '';
  }

  String toBaseUnitsLabel(
    double baseQty, {
    StoreVariant? variant,
    String? variantId,
  }) =>
      _hasMultiFor(variant, variantId)
          ? '${formatStock(baseQty, variant: variant, variantId: variantId)} (${formatQty(baseQty)} $unit)'
          : '${formatQty(baseQty)} $unit';

  StoreMaterial copyWith({
    String? name,
    String? category,
    String? unit,
    String? midUnit,
    double? unitsPerMid,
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
      midUnit: midUnit ?? this.midUnit,
      unitsPerMid: unitsPerMid ?? this.unitsPerMid,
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
        'midUnit': midUnit,
        'unitsPerMid': unitsPerMid,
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
        midUnit: json['midUnit'] as String? ?? '',
        unitsPerMid: (json['unitsPerMid'] as num?)?.toDouble() ?? 1,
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

  /// Actual unit the user chose on the voucher (e.g. "carton", "packet", or "pcs").
  final String enteredUnit;
  final double enteredQty;

  /// Signed change to store stock in **base units**: +qty for IN, -qty for OUT.
  final double qtyDelta;

  double get absQty => qtyDelta.abs();

  String get displayName =>
      variantLabel.isNotEmpty ? '$materialName ($variantLabel)' : materialName;

  /// Shows e.g. `+1 carton (+40 pcs)`, `−2 packet (−20 pcs)`, or `−5 pcs`.
  String formatMovementQty() {
    final sign = qtyDelta >= 0 ? '+' : '−';
    final baseText = '$sign${formatQty(qtyDelta.abs())} $unit';
    if (enteredUnit.isNotEmpty &&
        enteredUnit.toLowerCase() != unit.toLowerCase() &&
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
