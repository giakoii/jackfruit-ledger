import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Dịch vụ chụp nét 3x giao diện hóa đơn tiếng Việt và xuất 2 liên cùng lúc:
/// - In / Xuất PDF A4 chứa cả Liên 1 (Giao khách) và Liên 2 (Lưu nội bộ) có đường cắt giữa
/// - Lưu / Chia sẻ ảnh PNG cả 2 phiếu
/// - Gửi riêng ảnh Liên 1 sang Zalo cho khách
class ReceiptExportService {
  static Future<Uint8List> captureWidgetToPng(
    GlobalKey key, {
    double pixelRatio = 3.0,
  }) async {
    final context = key.currentContext;
    if (context == null) {
      throw StateError('Khung hóa đơn chưa sẵn sàng để chụp ảnh.');
    }
    final boundary = context.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Không tìm thấy RenderRepaintBoundary để xuất hóa đơn.');
    }
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Không thể mã hóa ảnh PNG cho hóa đơn.');
    }
    return byteData.buffer.asUint8List();
  }

  /// Xuất & mở hộp thoại In gốc (Android Print / iOS AirPrint) với 1 trang A4 gồm đủ 2 liên
  static Future<void> printOrExportDualPdf({
    required GlobalKey dualReceiptKey,
    required String receiptCode,
  }) async {
    final pngBytes = await captureWidgetToPng(dualReceiptKey, pixelRatio: 2.8);
    final pdfDoc = pw.Document();
    final pdfImage = pw.MemoryImage(pngBytes);

    pdfDoc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(18),
        build: (pw.Context ctx) {
          return pw.Center(
            child: pw.Image(
              pdfImage,
              fit: pw.BoxFit.contain,
            ),
          );
        },
      ),
    );

    final safeName = receiptCode.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    await Printing.layoutPdf(
      name: 'HoaDon2Lien_$safeName.pdf',
      onLayout: (PdfPageFormat format) async => pdfDoc.save(),
    );
  }

  /// Xuất ảnh PNG chứa đủ cả 2 phiếu và mở trình chia sẻ / lưu về máy
  static Future<void> shareDualImage({
    required GlobalKey dualReceiptKey,
    required String receiptCode,
    required String sellerName,
  }) async {
    final pngBytes = await captureWidgetToPng(dualReceiptKey, pixelRatio: 2.8);
    final dir = await getTemporaryDirectory();
    final safeName = receiptCode.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final file = File('${dir.path}/SoMit_2Lien_$safeName.png');
    await file.writeAsBytes(pngBytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Hóa đơn 2 liên $receiptCode',
      text: 'Hóa đơn 2 liên ($receiptCode) — Khách: $sellerName',
    );
  }

  /// Xuất riêng Liên 1 (Giao khách) và mở bảng chia sẻ hệ thống để gửi Zalo ngay
  static Future<void> shareCustomerCopyOnly({
    required GlobalKey customerCopyKey,
    required String receiptCode,
    required String sellerName,
    required String formattedTotal,
  }) async {
    final pngBytes = await captureWidgetToPng(customerCopyKey, pixelRatio: 3.0);
    final dir = await getTemporaryDirectory();
    final safeName = receiptCode.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final file = File('${dir.path}/SoMit_LienKhach_$safeName.png');
    await file.writeAsBytes(pngBytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Phiếu cân mít $receiptCode',
      text: 'Gửi $sellerName phiếu cân mít $receiptCode — Tổng cộng: $formattedTotal.',
    );
  }
}
