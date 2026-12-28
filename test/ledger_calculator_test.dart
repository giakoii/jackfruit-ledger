import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:so_mit/models/depot_sale.dart';
import 'package:so_mit/models/jackfruit_grade.dart';
import 'package:so_mit/models/ledger_data.dart';
import 'package:so_mit/models/price_round.dart';
import 'package:so_mit/models/purchase_receipt.dart';
import 'package:so_mit/models/shift_packet.dart';
import 'package:so_mit/services/ledger_calculator.dart';
import 'package:so_mit/services/ledger_storage.dart';
import 'package:so_mit/services/shift_transfer_service.dart';
import 'package:so_mit/utils/formatters.dart';

void main() {
  group('LedgerCalculator — Công thức tạm lỗ tụt giá & Lãi thực vựa lớn', () {
    const dateKey = '2026-12-28';

    final round1 = PriceRound(
      id: 'r1',
      dateKey: dateKey,
      roundNumber: 1,
      timestamp: DateTime(2026, 12, 28, 7, 0),
      pricesByGradeId: const {
        'grade_kem_lon': 30000,
        'grade_kem_nho': 20000,
      },
    );

    final round2 = PriceRound(
      id: 'r2',
      dateKey: dateKey,
      roundNumber: 2,
      timestamp: DateTime(2026, 12, 28, 14, 0),
      pricesByGradeId: const {
        'grade_kem_lon': 27000, // Tụt 3.000đ/kg
        'grade_kem_nho': 21000, // Tăng 1.000đ/kg
      },
    );

    final receipt1 = PurchaseReceipt(
      id: 'rcpt_1',
      code: '#SM-2812-01',
      dateKey: dateKey,
      timestamp: DateTime(2026, 12, 28, 8, 30),
      sellerName: 'Chú Ba',
      items: const [
        ReceiptLineItem(
          gradeId: 'grade_kem_lon',
          gradeName: 'Kem lớn',
          kg: 200,
          unitPrice: 30000, // Mua 30k, chiều tụt còn 27k -> tạm lỗ -600.000đ
        ),
        ReceiptLineItem(
          gradeId: 'grade_kem_nho',
          gradeName: 'Kem nhỏ',
          kg: 100,
          unitPrice: 20000, // Chiều tăng lên 21k -> không bị tạm lỗ
        ),
      ],
      roundNumber: 1,
      roundTimeLabel: '07:00',
      isPaid: true,
    );

    final cancelledReceipt = PurchaseReceipt(
      id: 'rcpt_cancelled',
      code: '#SM-2812-NV-01',
      dateKey: dateKey,
      timestamp: DateTime(2026, 12, 28, 9, 0),
      sellerName: 'Cô Tư',
      items: const [
        ReceiptLineItem(
          gradeId: 'grade_kem_lon',
          gradeName: 'Kem lớn',
          kg: 500,
          unitPrice: 30000,
        ),
      ],
      roundNumber: 1,
      roundTimeLabel: '07:00',
      isPaid: false,
      createdByRole: 'staff',
      createdByName: 'Nhân viên 1',
      isCancelled: true,
      cancelReason: 'Cân nhầm ký',
    );

    test('Tính chính xác tạm lỗ khi giá tụt trong ngày và bỏ qua phiếu đã hủy', () {
      final summary = LedgerCalculator.calculateDailySummary(
        dateKey: dateKey,
        allRounds: [round1, round2],
        allReceipts: [receipt1, cancelledReceipt],
        allDepotSales: const [],
      );

      expect(summary.totalPurchasedKg, 300.0);
      expect(summary.totalPurchaseCapital, 8000000);
      expect(summary.activeReceiptCount, 1);
      expect(summary.cancelledReceiptCount, 1);
      expect(summary.dropImpact.hasLoss, true);
      expect(summary.dropImpact.temporaryLoss, -600000);
      expect(summary.dropImpact.affectedKg, 200.0);
    });

    test('Tính chính xác lãi thực chốt bán cho vựa lớn sau khi trừ chi phí phụ', () {
      final depotSale = DepotSale(
        id: 'sale_1',
        dateKey: dateKey,
        timestamp: DateTime(2026, 12, 28, 17, 30),
        depotName: 'Vựa Út Tài',
        items: const [
          ReceiptLineItem(
            gradeId: 'grade_kem_lon',
            gradeName: 'Kem lớn',
            kg: 198,
            unitPrice: 31000, // 6.138.000
          ),
          ReceiptLineItem(
            gradeId: 'grade_kem_nho',
            gradeName: 'Kem nhỏ',
            kg: 100,
            unitPrice: 23000, // 2.300.000
          ),
        ],
        extraCost: 200000, // Tiền xe & bốc vác
      );

      final summary = LedgerCalculator.calculateDailySummary(
        dateKey: dateKey,
        allRounds: [round1, round2],
        allReceipts: [receipt1],
        allDepotSales: [depotSale],
      );

      // Doanh thu vựa = 8.438.000; Vốn mua = 8.000.000; Chi phí phụ = 200.000 -> Lãi thực = +238.000
      expect(summary.depotRevenue, 8438000);
      expect(summary.realizedProfit, 238000);
      expect(summary.kgDifference, -2.0);
    });

    test('Gộp file chốt ca 2 lần không bị nhân đôi phiếu', () {
      final base = LedgerData(
        grades: JackfruitGrade.defaultGrades(),
        priceRounds: [round1],
        receipts: [receipt1],
        depotSales: const [],
        recentSellers: const ['Chú Ba'],
      );

      final staffReceipt = PurchaseReceipt(
        id: 'rcpt_staff_1',
        code: '#SM-2812-NV-02',
        dateKey: dateKey,
        timestamp: DateTime(2026, 12, 28, 10, 0),
        sellerName: 'Anh Hùng',
        items: const [
          ReceiptLineItem(
            gradeId: 'grade_kem_lon',
            gradeName: 'Kem lớn',
            kg: 50,
            unitPrice: 30000,
          ),
        ],
        roundNumber: 1,
        roundTimeLabel: '07:00',
        isPaid: true,
        createdByRole: 'staff',
        createdByName: 'Tuấn',
      );

      final packet = ShiftClosingPacket(
        exportedAt: DateTime(2026, 12, 28, 18, 0),
        dateKey: dateKey,
        staffDisplayName: 'Tuấn',
        priceRounds: [round1, round2],
        receipts: [staffReceipt],
      );

      final firstMerge = ShiftTransferService.mergeShiftClosingIntoLedger(
        currentData: base,
        packet: packet,
      );
      expect(firstMerge.addedReceipts, 1);
      expect(firstMerge.addedPriceRounds, 1);
      expect(firstMerge.updatedData.receipts.length, 2);

      // Gộp lại lần 2 cùng gói đó -> 0 phiếu mới, 1 bỏ qua trùng
      final secondMerge = ShiftTransferService.mergeShiftClosingIntoLedger(
        currentData: firstMerge.updatedData,
        packet: packet,
      );
      expect(secondMerge.addedReceipts, 0);
      expect(secondMerge.skippedDuplicates, 1);
      expect(secondMerge.updatedData.receipts.length, 2);

      // Nhân viên đánh dấu hủy phiếu rồi gửi lại lần 3 -> cập nhật hủy
      final cancelledPacket = ShiftClosingPacket(
        exportedAt: DateTime(2026, 12, 28, 19, 0),
        dateKey: dateKey,
        staffDisplayName: 'Tuấn',
        priceRounds: [round1, round2],
        receipts: [
          staffReceipt.copyWith(isCancelled: true, cancelReason: 'Ghi nhầm khách'),
        ],
      );
      final thirdMerge = ShiftTransferService.mergeShiftClosingIntoLedger(
        currentData: secondMerge.updatedData,
        packet: cancelledPacket,
      );
      expect(thirdMerge.addedReceipts, 0);
      expect(thirdMerge.updatedReceipts, 1);
      expect(
        thirdMerge.updatedData.receipts
            .firstWhere((r) => r.id == 'rcpt_staff_1')
            .isCancelled,
        true,
      );

      // Gộp lại gói đã hủy thêm 1 lần nữa -> bỏ qua trùng
      final fourthMerge = ShiftTransferService.mergeShiftClosingIntoLedger(
        currentData: thirdMerge.updatedData,
        packet: cancelledPacket,
      );
      expect(fourthMerge.updatedReceipts, 0);
      expect(fourthMerge.skippedDuplicates, 1);
    });

    test('Tổng hợp tháng O(N) kế thừa đúng giá ngày trước khi ngày sau chưa có đợt mới', () {
      const day1 = '2026-12-27';
      const day2 = '2026-12-28';

      final rDay1 = PriceRound(
        id: 'rd1',
        dateKey: day1,
        roundNumber: 1,
        timestamp: DateTime(2026, 12, 27, 7, 0),
        pricesByGradeId: const {'grade_kem_lon': 28000},
      );
      final rcptDay1 = PurchaseReceipt(
        id: 'rc1',
        code: '#SM-2712-01',
        dateKey: day1,
        timestamp: DateTime(2026, 12, 27, 8, 0),
        sellerName: 'Chú Ba',
        items: const [
          ReceiptLineItem(
            gradeId: 'grade_kem_lon',
            gradeName: 'Kem lớn',
            kg: 100,
            unitPrice: 30000, // Tụt so với 28k -> -200.000
          ),
        ],
        roundNumber: 1,
        roundTimeLabel: '07:00',
        isPaid: true,
      );
      final rcptDay2 = PurchaseReceipt(
        id: 'rc2',
        code: '#SM-2812-01',
        dateKey: day2,
        timestamp: DateTime(2026, 12, 28, 9, 0),
        sellerName: 'Cô Tư',
        items: const [
          ReceiptLineItem(
            gradeId: 'grade_kem_lon',
            gradeName: 'Kem lớn',
            kg: 50,
            unitPrice: 29000, // Kế thừa giá 28k từ ngày 27 -> -50.000
          ),
        ],
        roundNumber: 1,
        roundTimeLabel: '07:00',
        isPaid: false,
      );

      final monthly = LedgerCalculator.calculateMonthlySummary(
        monthKey: '2026-12',
        allRounds: [rDay1],
        allReceipts: [rcptDay1, rcptDay2],
        allDepotSales: const [],
      );

      expect(monthly.activeReceiptCount, 2);
      expect(monthly.totalPurchasedKg, 150.0);
      expect(monthly.unpaidAmount, 1450000);
      expect(monthly.cumulativeDropLoss, -250000);
    });
  });

  group('AppFormatters — Số kg, tiền tệ & mã phiếu nhiều nhân viên', () {
    test('formatKg giữ đúng dấu âm trong khoảng (-1, 0)', () {
      expect(AppFormatters.formatKg(-0.5), '-0,5 kg');
      expect(AppFormatters.formatKg(-12.3), '-12,3 kg');
      expect(AppFormatters.formatKg(1240), '1.240 kg');
      expect(AppFormatters.formatKg(0), '0 kg');
      expect(AppFormatters.formatEditableKg(12.5), '12,5');
      expect(AppFormatters.formatEditableKg(1200), '1200');
      expect(AppFormatters.formatEditableKg(0), '');
    });

    test('parseWeightKg hiểu đúng 3 số lẻ thập phân, parseNumber giữ chuẩn phân cách nghìn tiền', () {
      expect(AppFormatters.parseWeightKg('12.500'), 12.5);
      expect(AppFormatters.parseWeightKg('12,5'), 12.5);
      expect(AppFormatters.parseWeightKg('1.250,5'), 1250.5);
      expect(AppFormatters.parseWeightKg('1,250.5'), 1250.5);
      expect(AppFormatters.parseNumber('28.000'), 28000.0);
      expect(AppFormatters.parseNumber('1.450.000'), 1450000.0);
    });

    test('Phân biệt mã phiếu giữa 2 máy nhân viên và trích đúng số thứ tự lớn nhất', () {
      final date = DateTime(2026, 12, 28);
      final tagTuan = AppFormatters.buildStaffCodeTag('Anh Tuấn', uid: 'uidA1');
      final tagHanh = AppFormatters.buildStaffCodeTag('Chị Hạnh', uid: 'uidB2');
      final tagNv1 = AppFormatters.buildStaffCodeTag('Nhân viên 1', uid: 'uidC3');

      final codeTuan = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagTuan);
      final codeHanh = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagHanh);
      final codeNv1 = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagNv1);
      final codeOwner = AppFormatters.generateReceiptCode(date, 3, isStaff: false);

      expect(codeTuan, isNot(equals(codeHanh)));
      expect(codeTuan, '#SM-2812-NV-AT-01');
      expect(codeHanh, '#SM-2812-NV-CH-01');
      expect(codeNv1, '#SM-2812-NV1-01');
      expect(codeOwner, '#SM-2812-03');

      final ownerPrefix = AppFormatters.receiptCodePrefix(date, isStaff: false);
      expect(AppFormatters.extractReceiptSequence(codeOwner, ownerPrefix), 3);
      expect(AppFormatters.extractReceiptSequence(codeTuan, ownerPrefix), isNull);
    });
  });

  group('LedgerStorage — Ghi file JSON tuần tự khi có nhiều cập nhật song song', () {
    test('Gọi save() 10 lần đồng thời không văng lỗi và giữ đúng bản mới nhất', () async {
      final tempDir = await Directory.systemTemp.createTemp('so_mit_storage_test_');
      try {
        final storage = LedgerStorage(directoryProvider: () async => tempDir);
        final base = LedgerData.initial();

        final futures = <Future<void>>[];
        for (int i = 1; i <= 10; i++) {
          futures.add(
            storage.save(
              base.copyWith(staffDisplayName: 'NV_$i'),
            ),
          );
        }
        await Future.wait(futures);

        final loaded = await storage.load();
        expect(loaded.staffDisplayName, 'NV_10');
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
