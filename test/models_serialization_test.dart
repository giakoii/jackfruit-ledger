import 'package:flutter_test/flutter_test.dart';
import 'package:so_mit/models/depot_sale.dart';
import 'package:so_mit/models/jackfruit_grade.dart';
import 'package:so_mit/models/ledger_data.dart';
import 'package:so_mit/models/price_round.dart';
import 'package:so_mit/models/purchase_receipt.dart';
import 'package:so_mit/models/shift_packet.dart';

void main() {
  group('Model JSON round-trip serialization', () {
    test('LedgerData and nested models preserve all fields across toJson/fromJson', () {
      const grade = JackfruitGrade(
        id: 'grade_custom',
        name: 'Kem nhất',
        shortCode: 'K1',
        colorValue: 0xFF244235,
        sortOrder: 0,
      );
      final round = PriceRound(
        id: 'round_1',
        dateKey: '2026-12-28',
        roundNumber: 2,
        timestamp: DateTime(2026, 12, 28, 13, 30),
        pricesByGradeId: const {'grade_custom': 32000},
        note: 'Tăng đầu giờ chiều',
        createdByName: 'Chủ vựa',
      );
      final receipt = PurchaseReceipt(
        id: 'rcpt_1',
        code: '#SM-2812-01',
        dateKey: '2026-12-28',
        timestamp: DateTime(2026, 12, 28, 14, 0),
        sellerName: 'Cô Tư',
        items: const [
          ReceiptLineItem(
            gradeId: 'grade_custom',
            gradeName: 'Kem nhất',
            kg: 150.5,
            unitPrice: 32000,
          ),
        ],
        roundNumber: 2,
        roundTimeLabel: '13:30',
        isPaid: false,
        note: 'Hẹn mai trả',
        createdByRole: 'staff',
        createdByName: 'Anh Tuấn',
        createdByUid: 'uid_tuan',
        isCancelled: true,
        cancelReason: 'Cân nhầm ký',
      );
      final sale = DepotSale(
        id: 'sale_1',
        dateKey: '2026-12-28',
        timestamp: DateTime(2026, 12, 28, 17, 15),
        depotName: 'Vựa Út Tài',
        items: const [
          ReceiptLineItem(
            gradeId: 'grade_custom',
            gradeName: 'Kem nhất',
            kg: 149.0,
            unitPrice: 34500,
          ),
        ],
        extraCost: 150000,
        note: 'Tiền xe',
      );
      final original = LedgerData(
        schemaVersion: 1,
        hasSelectedRole: true,
        deviceRole: UserRole.staff,
        staffDisplayName: 'Anh Tuấn',
        staffCanUpdatePrice: false,
        staffCanEditUnitPrice: true,
        cloudUid: 'uid_tuan',
        cloudEmail: 'tuan@somit.vn',
        cloudShopId: 'shop_abc1234567',
        shopProfile: const ShopProfile(
          shopName: 'Vựa Mít Miền Tây',
          phone: '0909 888 777',
          address: 'Cai Lậy, Tiền Giang',
        ),
        grades: const [grade],
        priceRounds: [round],
        receipts: [receipt],
        depotSales: [sale],
        recentSellers: const ['Cô Tư', 'Chú Ba'],
      );

      final restored = LedgerData.fromJson(original.toJson());

      expect(restored.hasSelectedRole, true);
      expect(restored.deviceRole, UserRole.staff);
      expect(restored.staffDisplayName, 'Anh Tuấn');
      expect(restored.staffCanUpdatePrice, false);
      expect(restored.staffCanEditUnitPrice, true);
      expect(restored.cloudUid, 'uid_tuan');
      expect(restored.cloudEmail, 'tuan@somit.vn');
      expect(restored.cloudShopId, 'shop_abc1234567');
      expect(restored.shopProfile.shopName, 'Vựa Mít Miền Tây');
      expect(restored.shopProfile.phone, '0909 888 777');
      expect(restored.shopProfile.address, 'Cai Lậy, Tiền Giang');
      expect(restored.grades.single.shortCode, 'K1');
      expect(restored.priceRounds.single.priceOf('grade_custom'), 32000);
      expect(restored.receipts.single.isCancelled, true);
      expect(restored.receipts.single.cancelReason, 'Cân nhầm ký');
      expect(restored.receipts.single.createdByUid, 'uid_tuan');
      expect(restored.depotSales.single.extraCost, 150000);
      expect(restored.recentSellers, ['Cô Tư', 'Chú Ba']);
    });

    test('Legacy JSON without cloud session fields deserializes safely with empty defaults', () {
      final legacy = <String, dynamic>{
        'schemaVersion': 1,
        'hasSelectedRole': true,
        'deviceRole': 'owner',
        'grades': [],
        'priceRounds': [],
        'receipts': [],
        'depotSales': [],
        'recentSellers': ['Chú Ba'],
      };

      final restored = LedgerData.fromJson(legacy);
      expect(restored.cloudUid, '');
      expect(restored.cloudEmail, '');
      expect(restored.cloudShopId, '');
      expect(restored.deviceRole, UserRole.owner);
      expect(restored.grades, isNotEmpty);
    });

    test('PriceHandoverPacket and ShiftClosingPacket round-trip cleanly and reject wrong tags', () {
      final round = PriceRound(
        id: 'r1',
        dateKey: '2026-12-28',
        roundNumber: 1,
        timestamp: DateTime(2026, 12, 28, 7, 0),
        pricesByGradeId: const {'grade_kem_lon': 30000},
      );
      final handover = PriceHandoverPacket(
        exportedAt: DateTime(2026, 12, 28, 7, 5),
        staffDisplayName: 'Anh Tuấn',
        staffCanUpdatePrice: true,
        staffCanEditUnitPrice: false,
        shopProfile: const ShopProfile(),
        grades: JackfruitGrade.defaultGrades(),
        todayPriceRounds: [round],
        recentSellers: kDefaultRecentSellers,
      );
      final parsedHandover = PriceHandoverPacket.fromJson(handover.toJson());
      expect(parsedHandover.staffDisplayName, 'Anh Tuấn');
      expect(parsedHandover.todayPriceRounds.single.id, 'r1');

      final closing = ShiftClosingPacket(
        exportedAt: DateTime(2026, 12, 28, 18, 0),
        dateKey: '2026-12-28',
        staffDisplayName: 'Anh Tuấn',
        priceRounds: [round],
        receipts: const [],
      );
      final parsedClosing = ShiftClosingPacket.fromJson(closing.toJson());
      expect(parsedClosing.dateKey, '2026-12-28');
      expect(parsedClosing.priceRounds.single.id, 'r1');

      expect(
        () => PriceHandoverPacket.fromJson({'packetType': 'WRONG'}),
        throwsFormatException,
      );
      expect(
        () => ShiftClosingPacket.fromJson({'packetType': 'WRONG'}),
        throwsFormatException,
      );
    });
  });
}
