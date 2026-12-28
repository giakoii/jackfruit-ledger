import '../utils/json_helpers.dart';
import 'purchase_receipt.dart';

/// Chuyến xuất bán chốt cho vựa lớn (chỉ Chủ vựa xem & nhập)
class DepotSale {
  final String id;
  final String dateKey; // yyyy-MM-dd
  final DateTime timestamp;
  final String depotName;
  final List<ReceiptLineItem> items;
  final int extraCost; // Tiền xe, bốc vác, chi phí phụ
  final String note;

  const DepotSale({
    required this.id,
    required this.dateKey,
    required this.timestamp,
    required this.depotName,
    required this.items,
    this.extraCost = 0,
    this.note = '',
  });

  double get totalKg => items.fold(0.0, (sum, item) => sum + item.kg);

  int get totalRevenue => items.fold(0, (sum, item) => sum + item.lineTotal);

  DepotSale copyWith({
    String? id,
    String? dateKey,
    DateTime? timestamp,
    String? depotName,
    List<ReceiptLineItem>? items,
    int? extraCost,
    String? note,
  }) {
    return DepotSale(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      timestamp: timestamp ?? this.timestamp,
      depotName: depotName ?? this.depotName,
      items: items ?? this.items,
      extraCost: extraCost ?? this.extraCost,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dateKey': dateKey,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'depotName': depotName,
      'items': items.map((e) => e.toJson()).toList(),
      'extraCost': extraCost,
      'note': note,
    };
  }

  factory DepotSale.fromJson(Map<String, dynamic> json) {
    return DepotSale(
      id: (json['id'] ?? '').toString(),
      dateKey: (json['dateKey'] ?? '').toString(),
      timestamp: JsonHelpers.parseTimestamp(json['timestamp']),
      depotName: (json['depotName'] ?? 'Vựa lớn').toString(),
      items: JsonHelpers.parseModelList(json['items'], ReceiptLineItem.fromJson),
      extraCost: (json['extraCost'] as num?)?.round() ?? 0,
      note: (json['note'] ?? '').toString(),
    );
  }
}
