import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/ledger_data.dart';
import '../models/price_round.dart';
import '../models/shift_packet.dart';
import '../services/ledger_calculator.dart';
import '../utils/json_helpers.dart';

class ShiftMergeResult {
  final LedgerData updatedData;
  final String staffDisplayName;
  final int addedReceipts;
  final int updatedReceipts;
  final int skippedDuplicates;
  final int addedPriceRounds;

  const ShiftMergeResult({
    required this.updatedData,
    required this.staffDisplayName,
    required this.addedReceipts,
    required this.updatedReceipts,
    required this.skippedDuplicates,
    required this.addedPriceRounds,
  });
}

/// Cơ chế gửi Bảng Giá / Gộp Chốt Ca qua Zalo (dự phòng khi chạy 100% offline chưa gắn Firebase)
class ShiftTransferService {
  static Future<void> exportPriceHandover({
    required LedgerData data,
    required String dateKey,
    required String staffName,
  }) async {
    final dayRounds = LedgerCalculator.roundsForDate(data.priceRounds, dateKey);
    final latest = LedgerCalculator.effectiveLatestRound(data.priceRounds, dateKey);
    final roundsToSend = dayRounds.isNotEmpty
        ? dayRounds
        : (latest != null ? [latest] : <PriceRound>[]);

    final packet = PriceHandoverPacket(
      exportedAt: DateTime.now(),
      staffDisplayName: staffName.trim().isEmpty ? 'Nhân viên' : staffName.trim(),
      staffCanUpdatePrice: data.staffCanUpdatePrice,
      staffCanEditUnitPrice: data.staffCanEditUnitPrice,
      shopProfile: data.shopProfile,
      grades: data.grades,
      todayPriceRounds: roundsToSend,
      recentSellers: data.recentSellers,
    );

    final dir = await getTemporaryDirectory();
    final shortDate = dateKey.replaceAll('-', '').substring(4);
    final file = File('${dir.path}/somit_banggia_$shortDate.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(packet.toJson()),
      encoding: utf8,
      flush: true,
    );

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Bảng giá mít ngày $dateKey cho $staffName',
      text: 'Gửi bảng giá mít ngày $dateKey — Mở Sổ Mít trên máy nhân viên rồi chọn "Nạp bảng giá từ Chủ".',
    );
  }

  static Future<PriceHandoverPacket?> pickPriceHandover() async {
    final map = await JsonHelpers.pickAndDecodeJsonMap();
    if (map == null) return null;
    return PriceHandoverPacket.fromJson(map);
  }

  static Future<void> exportShiftClosing({
    required LedgerData data,
    required String dateKey,
  }) async {
    final dayRounds = LedgerCalculator.roundsForDate(data.priceRounds, dateKey);
    final dayReceipts = data.receipts.where((r) => r.dateKey == dateKey).toList();

    final packet = ShiftClosingPacket(
      exportedAt: DateTime.now(),
      dateKey: dateKey,
      staffDisplayName: data.staffDisplayName,
      priceRounds: dayRounds,
      receipts: dayReceipts,
    );

    final dir = await getTemporaryDirectory();
    final shortDate = dateKey.replaceAll('-', '').substring(4);
    final file = File('${dir.path}/somit_chotca_$shortDate.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(packet.toJson()),
      encoding: utf8,
      flush: true,
    );

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Chốt ca ngày $dateKey (${data.staffDisplayName})',
      text: 'Chốt ca ngày $dateKey gồm ${dayReceipts.length} phiếu cân — Mở Sổ Mít máy Chủ rồi chọn "Nhận & Gộp chốt ca".',
    );
  }

  static Future<ShiftClosingPacket?> pickShiftClosing() async {
    final map = await JsonHelpers.pickAndDecodeJsonMap();
    if (map == null) return null;
    return ShiftClosingPacket.fromJson(map);
  }

  /// Logic gộp chốt ca thuần túy (chống nhân đôi nếu lỡ nạp 2 lần) — dễ Unit Test
  static ShiftMergeResult mergeShiftClosingIntoLedger({
    required LedgerData currentData,
    required ShiftClosingPacket packet,
  }) {
    final existingReceiptsById = {
      for (final r in currentData.receipts) r.id: r,
    };
    int addedReceipts = 0;
    int updatedReceipts = 0;
    int skippedDuplicates = 0;

    for (final incoming in packet.receipts) {
      final existing = existingReceiptsById[incoming.id];
      if (existing == null) {
        existingReceiptsById[incoming.id] = incoming;
        addedReceipts++;
      } else if (!existing.isCancelled && incoming.isCancelled) {
        // Cập nhật nếu nhân viên vừa đánh dấu hủy phiếu sau lần gộp trước
        existingReceiptsById[incoming.id] = incoming;
        updatedReceipts++;
      } else {
        skippedDuplicates++;
      }
    }

    final existingRoundsById = {
      for (final r in currentData.priceRounds) r.id: r,
    };
    int addedRounds = 0;
    for (final incomingRound in packet.priceRounds) {
      if (!existingRoundsById.containsKey(incomingRound.id)) {
        existingRoundsById[incomingRound.id] = incomingRound;
        addedRounds++;
      }
    }

    final mergedReceipts = existingReceiptsById.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final mergedRounds = existingRoundsById.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final sellers = {...currentData.recentSellers};
    for (final r in packet.receipts) {
      if (r.sellerName.trim().isNotEmpty) {
        sellers.add(r.sellerName.trim());
      }
    }

    return ShiftMergeResult(
      updatedData: currentData.copyWith(
        receipts: mergedReceipts,
        priceRounds: mergedRounds,
        recentSellers: sellers.take(kMaxRecentSellers).toList(),
      ),
      staffDisplayName: packet.staffDisplayName,
      addedReceipts: addedReceipts,
      updatedReceipts: updatedReceipts,
      skippedDuplicates: skippedDuplicates,
      addedPriceRounds: addedRounds,
    );
  }
}
