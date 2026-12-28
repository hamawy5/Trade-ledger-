enum StoreMovementType {
  /// New materials entering the store (+qty).
  stockIn,

  /// Materials exiting the store to shop/customer (-qty).
  stockOut,

  /// Manual recount, damage, or return adjustment (+/-qty).
  adjustment,
}

class StoreMaterial {
  const StoreMaterial({
    required this.id,
    required this.name,
    this.category = '',
    this.unit = 'pcs',
    this.lowStockThreshold = 5,
    this.currentQty = 0,
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String name;
  final String category;
  final String unit;
  final double lowStockThreshold;
  final double currentQty;
  final String notes;
  final DateTime createdAt;

  bool get isFinished => currentQty <= 0.001;
  bool get isLowStock => !isFinished && currentQty <= lowStockThreshold;
  bool get isInStock => currentQty > lowStockThreshold;

  StoreMaterial copyWith({
    String? name,
    String? category,
    String? unit,
    double? lowStockThreshold,
    double? currentQty,
    String? notes,
  }) {
    return StoreMaterial(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      unit: unit ?? this.unit,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      currentQty: currentQty ?? this.currentQty,
      notes: notes ?? this.notes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'unit': unit,
        'lowStockThreshold': lowStockThreshold,
        'currentQty': currentQty,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
      };

  factory StoreMaterial.fromJson(Map<String, dynamic> json) => StoreMaterial(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        category: json['category'] as String? ?? '',
        unit: json['unit'] as String? ?? 'pcs',
        lowStockThreshold:
            (json['lowStockThreshold'] as num?)?.toDouble() ?? 5,
        currentQty: (json['currentQty'] as num?)?.toDouble() ?? 0,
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
    required this.unit,
    required this.qtyDelta,
  });

  final String materialId;
  final String materialName;
  final String unit;

  /// Signed change to store stock: +qty for stockIn, -qty for stockOut, +/- for adjustment.
  final double qtyDelta;

  double get absQty => qtyDelta.abs();

  Map<String, dynamic> toJson() => {
        'materialId': materialId,
        'materialName': materialName,
        'unit': unit,
        'qtyDelta': qtyDelta,
      };

  factory StoreVoucherItem.fromJson(Map<String, dynamic> json) =>
      StoreVoucherItem(
        materialId: json['materialId'] as String? ?? '',
        materialName: json['materialName'] as String? ?? '',
        unit: json['unit'] as String? ?? 'pcs',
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
  return qty.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}
