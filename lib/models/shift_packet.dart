import '../utils/json_helpers.dart';
import 'jackfruit_grade.dart';
import 'ledger_data.dart';
import 'price_round.dart';
import 'purchase_receipt.dart';

/// Gói JSON gửi từ Máy Chủ -> Máy Nhân Viên (dự phòng khi không dùng mạng Firebase)
class PriceHandoverPacket {
  static const String typeTag = 'SOMIT_PRICE_HANDOVER_V1';

  final String packetType;
  final DateTime exportedAt;
  final String staffDisplayName;
  final bool staffCanUpdatePrice;
  final bool staffCanEditUnitPrice;
  final ShopProfile shopProfile;
  final List<JackfruitGrade> grades;
  final List<PriceRound> todayPriceRounds;
  final List<String> recentSellers;

  const PriceHandoverPacket({
    this.packetType = typeTag,
    required this.exportedAt,
    required this.staffDisplayName,
    required this.staffCanUpdatePrice,
    required this.staffCanEditUnitPrice,
    required this.shopProfile,
    required this.grades,
    required this.todayPriceRounds,
    required this.recentSellers,
  });

  Map<String, dynamic> toJson() {
    return {
      'packetType': packetType,
      'exportedAt': exportedAt.millisecondsSinceEpoch,
      'staffDisplayName': staffDisplayName,
      'staffCanUpdatePrice': staffCanUpdatePrice,
      'staffCanEditUnitPrice': staffCanEditUnitPrice,
      'shopProfile': shopProfile.toJson(),
      'grades': grades.map((e) => e.toJson()).toList(),
      'todayPriceRounds': todayPriceRounds.map((e) => e.toJson()).toList(),
      'recentSellers': recentSellers,
    };
  }

  factory PriceHandoverPacket.fromJson(Map<String, dynamic> json) {
    if (json['packetType'] != typeTag) {
      throw const FormatException('File này không phải Gói Bảng Giá từ Chủ vựa.');
    }
    return PriceHandoverPacket(
      exportedAt: JsonHelpers.parseTimestamp(json['exportedAt']),
      staffDisplayName: (json['staffDisplayName'] ?? 'Nhân viên').toString(),
      staffCanUpdatePrice: json['staffCanUpdatePrice'] != false,
      staffCanEditUnitPrice: json['staffCanEditUnitPrice'] == true,
      shopProfile: json['shopProfile'] is Map
          ? ShopProfile.fromJson(Map<String, dynamic>.from(json['shopProfile']))
          : const ShopProfile(),
      grades: JsonHelpers.parseModelList(json['grades'], JackfruitGrade.fromJson),
      todayPriceRounds: JsonHelpers.parseModelList(
        json['todayPriceRounds'],
        PriceRound.fromJson,
      ),
      recentSellers: (json['recentSellers'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

/// Gói JSON chốt ca gửi từ Máy Nhân Viên -> Máy Chủ (dự phòng khi chạy thuần offline)
class ShiftClosingPacket {
  static const String typeTag = 'SOMIT_SHIFT_CLOSING_V1';

  final String packetType;
  final DateTime exportedAt;
  final String dateKey;
  final String staffDisplayName;
  final List<PriceRound> priceRounds;
  final List<PurchaseReceipt> receipts;

  const ShiftClosingPacket({
    this.packetType = typeTag,
    required this.exportedAt,
    required this.dateKey,
    required this.staffDisplayName,
    required this.priceRounds,
    required this.receipts,
  });

  Map<String, dynamic> toJson() {
    return {
      'packetType': packetType,
      'exportedAt': exportedAt.millisecondsSinceEpoch,
      'dateKey': dateKey,
      'staffDisplayName': staffDisplayName,
      'priceRounds': priceRounds.map((e) => e.toJson()).toList(),
      'receipts': receipts.map((e) => e.toJson()).toList(),
    };
  }

  factory ShiftClosingPacket.fromJson(Map<String, dynamic> json) {
    if (json['packetType'] != typeTag) {
      throw const FormatException('File này không phải File Chốt Ca của nhân viên.');
    }
    return ShiftClosingPacket(
      exportedAt: JsonHelpers.parseTimestamp(json['exportedAt']),
      dateKey: (json['dateKey'] ?? '').toString(),
      staffDisplayName: (json['staffDisplayName'] ?? 'Nhân viên').toString(),
      priceRounds: JsonHelpers.parseModelList(json['priceRounds'], PriceRound.fromJson),
      receipts: JsonHelpers.parseModelList(json['receipts'], PurchaseReceipt.fromJson),
    );
  }
}
