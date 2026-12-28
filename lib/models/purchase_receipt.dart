import '../utils/json_helpers.dart';

class ReceiptLineItem {
  final String gradeId;
  final String gradeName; // Snapshot tên loại mít tránh mất khi đổi/xóa danh mục
  final double kg;
  final int unitPrice; // VND/kg

  const ReceiptLineItem({
    required this.gradeId,
    required this.gradeName,
    required this.kg,
    required this.unitPrice,
  });

  int get lineTotal => (kg * unitPrice).round();

  ReceiptLineItem copyWith({
    String? gradeId,
    String? gradeName,
    double? kg,
    int? unitPrice,
  }) {
    return ReceiptLineItem(
      gradeId: gradeId ?? this.gradeId,
      gradeName: gradeName ?? this.gradeName,
      kg: kg ?? this.kg,
      unitPrice: unitPrice ?? this.unitPrice,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'gradeId': gradeId,
      'gradeName': gradeName,
      'kg': kg,
      'unitPrice': unitPrice,
    };
  }

  factory ReceiptLineItem.fromJson(Map<String, dynamic> json) {
    return ReceiptLineItem(
      gradeId: (json['gradeId'] ?? '').toString(),
      gradeName: (json['gradeName'] ?? '').toString(),
      kg: (json['kg'] as num?)?.toDouble() ?? 0.0,
      unitPrice: (json['unitPrice'] as num?)?.round() ?? 0,
    );
  }
}

class PurchaseReceipt {
  final String id;
  final String code; // #SM-0912-01, #SM-0912-NV1-01 hoặc #SM-0912-NV-AT-01
  final String dateKey; // yyyy-MM-dd
  final DateTime timestamp;
  final String sellerName;
  final List<ReceiptLineItem> items;
  final int roundNumber;
  final String roundTimeLabel;
  final bool isPaid;
  final String note;
  final String createdByRole; // 'owner' | 'staff'
  final String createdByName;
  final String createdByUid;
  final bool isCancelled;
  final String cancelReason;

  const PurchaseReceipt({
    required this.id,
    required this.code,
    required this.dateKey,
    required this.timestamp,
    required this.sellerName,
    required this.items,
    required this.roundNumber,
    required this.roundTimeLabel,
    required this.isPaid,
    this.note = '',
    this.createdByRole = 'owner',
    this.createdByName = 'Chủ vựa',
    this.createdByUid = '',
    this.isCancelled = false,
    this.cancelReason = '',
  });

  double get totalKg => items.fold(0.0, (sum, item) => sum + item.kg);

  int get totalAmount => items.fold(0, (sum, item) => sum + item.lineTotal);

  PurchaseReceipt copyWith({
    String? id,
    String? code,
    String? dateKey,
    DateTime? timestamp,
    String? sellerName,
    List<ReceiptLineItem>? items,
    int? roundNumber,
    String? roundTimeLabel,
    bool? isPaid,
    String? note,
    String? createdByRole,
    String? createdByName,
    String? createdByUid,
    bool? isCancelled,
    String? cancelReason,
  }) {
    return PurchaseReceipt(
      id: id ?? this.id,
      code: code ?? this.code,
      dateKey: dateKey ?? this.dateKey,
      timestamp: timestamp ?? this.timestamp,
      sellerName: sellerName ?? this.sellerName,
      items: items ?? this.items,
      roundNumber: roundNumber ?? this.roundNumber,
      roundTimeLabel: roundTimeLabel ?? this.roundTimeLabel,
      isPaid: isPaid ?? this.isPaid,
      note: note ?? this.note,
      createdByRole: createdByRole ?? this.createdByRole,
      createdByName: createdByName ?? this.createdByName,
      createdByUid: createdByUid ?? this.createdByUid,
      isCancelled: isCancelled ?? this.isCancelled,
      cancelReason: cancelReason ?? this.cancelReason,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'dateKey': dateKey,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'sellerName': sellerName,
      'items': items.map((e) => e.toJson()).toList(),
      'totalKg': totalKg,
      'totalAmount': totalAmount,
      'roundNumber': roundNumber,
      'roundTimeLabel': roundTimeLabel,
      'isPaid': isPaid,
      'note': note,
      'createdByRole': createdByRole,
      'createdByName': createdByName,
      'createdByUid': createdByUid,
      'isCancelled': isCancelled,
      'cancelReason': cancelReason,
    };
  }

  factory PurchaseReceipt.fromJson(Map<String, dynamic> json) {
    return PurchaseReceipt(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      dateKey: (json['dateKey'] ?? '').toString(),
      timestamp: JsonHelpers.parseTimestamp(json['timestamp']),
      sellerName: (json['sellerName'] ?? '').toString(),
      items: JsonHelpers.parseModelList(json['items'], ReceiptLineItem.fromJson),
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      roundTimeLabel: (json['roundTimeLabel'] ?? '').toString(),
      isPaid: json['isPaid'] == true,
      note: (json['note'] ?? '').toString(),
      createdByRole: (json['createdByRole'] ?? 'owner').toString(),
      createdByName: (json['createdByName'] ?? 'Chủ vựa').toString(),
      createdByUid: (json['createdByUid'] ?? '').toString(),
      isCancelled: json['isCancelled'] == true,
      cancelReason: (json['cancelReason'] ?? '').toString(),
    );
  }
}
