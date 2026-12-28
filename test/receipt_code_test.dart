import 'package:flutter_test/flutter_test.dart';
import 'package:so_mit/models/purchase_receipt.dart';
import 'package:so_mit/utils/formatters.dart';

void main() {
  group('PurchaseReceipt & ReceiptLineItem — Tính tổng ký và tiền', () {
    test('Tính chính xác lineTotal làm tròn và tổng phiếu nhiều loại mít', () {
      const item1 = ReceiptLineItem(
        gradeId: 'grade_kem_lon',
        gradeName: 'Kem lớn',
        kg: 12.5,
        unitPrice: 29500, // 368750
      );
      const item2 = ReceiptLineItem(
        gradeId: 'grade_kem_nho',
        gradeName: 'Kem nhỏ',
        kg: 7.3,
        unitPrice: 19333, // 141130.9 -> 141131
      );
      final receipt = PurchaseReceipt(
        id: 'rcpt_1',
        code: '#SM-2812-01',
        dateKey: '2026-12-28',
        timestamp: DateTime(2026, 12, 28, 8, 15),
        sellerName: 'Chú Ba',
        items: const [item1, item2],
        roundNumber: 1,
        roundTimeLabel: '07:00',
        isPaid: true,
      );

      expect(item1.lineTotal, 368750);
      expect(item2.lineTotal, 141131);
      expect(receipt.totalKg, closeTo(19.8, 0.0001));
      expect(receipt.totalAmount, 509881);
    });
  });

  group('Multi-staff receipt code generation', () {
    final date = DateTime(2026, 12, 28);

    test('Sinh mã phiếu khác nhau cho nhiều nhân viên và fallback UID khi tên chung chung', () {
      final tagTuan = AppFormatters.buildStaffCodeTag('Anh Tuấn', uid: 'abc123');
      final tagHanh = AppFormatters.buildStaffCodeTag('Chị Hạnh', uid: 'def456');
      final tagGenericA = AppFormatters.buildStaffCodeTag('Nhân viên', uid: '9a77xx');
      final tagGenericB = AppFormatters.buildStaffCodeTag('Nhân viên', uid: '4b88yy');
      final tagNv2 = AppFormatters.buildStaffCodeTag('Nhân viên 2', uid: 'xyz');

      final codeTuan = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagTuan);
      final codeHanh = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagHanh);
      final codeGenericA = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagGenericA);
      final codeGenericB = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagGenericB);
      final codeNv2 = AppFormatters.generateReceiptCode(date, 1, isStaff: true, staffTag: tagNv2);

      expect(codeTuan, '#SM-2812-NV-AT-01');
      expect(codeHanh, '#SM-2812-NV-CH-01');
      expect(codeGenericA, '#SM-2812-NV9A-01');
      expect(codeGenericB, '#SM-2812-NV4B-01');
      expect(codeNv2, '#SM-2812-NV2-01');
      expect({codeTuan, codeHanh, codeGenericA, codeGenericB, codeNv2}.length, 5);
    });

    test('Trích xuất đúng số thứ tự theo từng tiền tố, không lẫn giữa chủ và nhân viên', () {
      final ownerPrefix = AppFormatters.receiptCodePrefix(date, isStaff: false);
      final staffPrefix = AppFormatters.receiptCodePrefix(
        date,
        isStaff: true,
        staffTag: AppFormatters.buildStaffCodeTag('Anh Tuấn'),
      );

      expect(AppFormatters.extractReceiptSequence('#SM-2812-07', ownerPrefix), 7);
      expect(AppFormatters.extractReceiptSequence('#SM-2812-12', ownerPrefix), 12);
      expect(AppFormatters.extractReceiptSequence('#SM-2812-NV-AT-04', ownerPrefix), isNull);
      expect(AppFormatters.extractReceiptSequence('#SM-2812-NV-AT-04', staffPrefix), 4);
      expect(AppFormatters.extractReceiptSequence('#SM-2812-NV-CH-04', staffPrefix), isNull);
    });
  });
}
