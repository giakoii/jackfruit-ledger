import '../models/depot_sale.dart';
import '../models/jackfruit_grade.dart';
import '../models/price_round.dart';
import '../models/purchase_receipt.dart';
import '../utils/formatters.dart';

class GradePriceSnapshot {
  final JackfruitGrade grade;
  final int currentPrice;
  final int diffFromPrevious; // >0 tăng, <0 giảm, 0 giữ nguyên
  final List<PriceRoundPoint> intradayHistory;

  const GradePriceSnapshot({
    required this.grade,
    required this.currentPrice,
    required this.diffFromPrevious,
    required this.intradayHistory,
  });
}

class PriceRoundPoint {
  final int roundNumber;
  final String label;
  final int price;

  const PriceRoundPoint({
    required this.roundNumber,
    required this.label,
    required this.price,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PriceRoundPoint &&
            other.roundNumber == roundNumber &&
            other.label == label &&
            other.price == price;
  }

  @override
  int get hashCode => Object.hash(roundNumber, label, price);
}

class IntradayDropImpact {
  /// Số tiền âm (hoặc 0) thể hiện mức tạm lỗ do đợt giá mới tụt thấp hơn giá đã mua trước đó
  final int temporaryLoss;
  final double affectedKg;
  final int affectedReceiptCount;

  const IntradayDropImpact({
    required this.temporaryLoss,
    required this.affectedKg,
    required this.affectedReceiptCount,
  });

  bool get hasLoss => temporaryLoss < 0;
}

class DailySummary {
  final String dateKey;
  final PriceRound? latestRound;
  final double totalPurchasedKg;
  final int totalPurchaseCapital;
  final int activeReceiptCount;
  final int cancelledReceiptCount;
  final int unpaidAmount;
  final int unpaidCount;
  final IntradayDropImpact dropImpact;
  final int depotSaleCount;
  final double depotSoldKg;
  final int depotRevenue;
  final int depotExtraCost;

  const DailySummary({
    required this.dateKey,
    required this.latestRound,
    required this.totalPurchasedKg,
    required this.totalPurchaseCapital,
    required this.activeReceiptCount,
    required this.cancelledReceiptCount,
    required this.unpaidAmount,
    required this.unpaidCount,
    required this.dropImpact,
    required this.depotSaleCount,
    required this.depotSoldKg,
    required this.depotRevenue,
    required this.depotExtraCost,
  });

  bool get hasDepotSale => depotSaleCount > 0;

  /// Lãi / lỗ thực chốt chuyến (Tiền bán vựa lớn - Tổng vốn mua - Chi phí phụ)
  int get realizedProfit => depotRevenue - totalPurchaseCapital - depotExtraCost;

  /// Hao hụt số ký (nếu có) giữa lúc cân mua và lúc cân tại vựa lớn
  double get kgDifference => depotSoldKg - totalPurchasedKg;
}

class MonthlySummary {
  final String monthKey;
  final double totalPurchasedKg;
  final int totalPurchaseCapital;
  final int activeReceiptCount;
  final int unpaidAmount;
  final int totalDepotRevenue;
  final int totalDepotExtraCost;
  final int totalDepotSaleCount;
  final int realizedProfit;
  final int cumulativeDropLoss;

  const MonthlySummary({
    required this.monthKey,
    required this.totalPurchasedKg,
    required this.totalPurchaseCapital,
    required this.activeReceiptCount,
    required this.unpaidAmount,
    required this.totalDepotRevenue,
    required this.totalDepotExtraCost,
    required this.totalDepotSaleCount,
    required this.realizedProfit,
    required this.cumulativeDropLoss,
  });
}

class PriceChartData {
  final List<PriceRoundPoint> points;
  final int highPrice;
  final int lowPrice;

  const PriceChartData({
    required this.points,
    required this.highPrice,
    required this.lowPrice,
  });
}

class LedgerCalculator {
  static int _compareRounds(PriceRound a, PriceRound b) {
    final dateCmp = a.dateKey.compareTo(b.dateKey);
    if (dateCmp != 0) return dateCmp;
    final roundCmp = a.roundNumber.compareTo(b.roundNumber);
    if (roundCmp != 0) return roundCmp;
    return a.timestamp.compareTo(b.timestamp);
  }

  /// Lấy danh sách đợt giá của 1 ngày, sắp xếp tăng dần theo thứ tự đợt / thời gian
  static List<PriceRound> roundsForDate(List<PriceRound> allRounds, String dateKey) {
    final list = allRounds.where((r) => r.dateKey == dateKey).toList()
      ..sort(_compareRounds);
    return list;
  }

  /// Lấy đợt giá mới nhất áp dụng cho 1 ngày (nếu ngày đó chưa có thì lấy đợt gần nhất trước đó)
  static PriceRound? effectiveLatestRound(List<PriceRound> allRounds, String dateKey) {
    PriceRound? bestOnDate;
    PriceRound? bestEarlier;
    for (final r in allRounds) {
      final cmp = r.dateKey.compareTo(dateKey);
      if (cmp == 0) {
        if (bestOnDate == null || _compareRounds(r, bestOnDate) > 0) {
          bestOnDate = r;
        }
      } else if (cmp < 0) {
        if (bestEarlier == null || _compareRounds(r, bestEarlier) > 0) {
          bestEarlier = r;
        }
      }
    }
    return bestOnDate ?? bestEarlier;
  }

  /// Dựng danh sách bảng giá hiển thị cho màn hình chính
  static List<GradePriceSnapshot> buildPriceBoard({
    required List<JackfruitGrade> grades,
    required List<PriceRound> allRounds,
    required String dateKey,
  }) {
    final sortedGrades = [...grades]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final dayRounds = roundsForDate(allRounds, dateKey);
    final latest = dayRounds.isNotEmpty ? dayRounds.last : effectiveLatestRound(allRounds, dateKey);
    final previous = dayRounds.length >= 2 ? dayRounds[dayRounds.length - 2] : null;

    return sortedGrades.map((grade) {
      final currentPrice = latest?.priceOf(grade.id) ?? 0;
      final prevPrice = previous?.priceOf(grade.id) ?? currentPrice;
      final diff = previous == null ? 0 : (currentPrice - prevPrice);

      final history = dayRounds.map((r) {
        return PriceRoundPoint(
          roundNumber: r.roundNumber,
          label: AppFormatters.formatTime(r.timestamp),
          price: r.priceOf(grade.id),
        );
      }).toList();

      return GradePriceSnapshot(
        grade: grade,
        currentPrice: currentPrice,
        diffFromPrevious: diff,
        intradayHistory: history,
      );
    }).toList();
  }

  /// Tính khoản tạm lỗ khi giá đợt mới nhất tụt thấp hơn giá đã mua ở các phiếu trước trong cùng ngày.
  /// Phiếu đã bị đánh dấu hủy (isCancelled == true) sẽ tự động bị loại bỏ.
  static IntradayDropImpact calculateIntradayDropImpact({
    required List<PurchaseReceipt> dayReceipts,
    required PriceRound? latestRound,
  }) {
    if (latestRound == null) {
      return const IntradayDropImpact(
        temporaryLoss: 0,
        affectedKg: 0,
        affectedReceiptCount: 0,
      );
    }

    int totalLoss = 0;
    double affectedKg = 0;
    final affectedReceiptIds = <String>{};

    for (final receipt in dayReceipts) {
      if (receipt.isCancelled) continue;
      for (final item in receipt.items) {
        final latestPrice = latestRound.priceOf(item.gradeId);
        // Chỉ tính khi loại mít có niêm yết giá ở đợt mới nhất và giá mới thấp hơn giá đã mua
        if (latestPrice > 0 && latestPrice < item.unitPrice) {
          final delta = ((latestPrice - item.unitPrice) * item.kg).round(); // số âm
          totalLoss += delta;
          affectedKg += item.kg;
          affectedReceiptIds.add(receipt.id);
        }
      }
    }

    return IntradayDropImpact(
      temporaryLoss: totalLoss,
      affectedKg: affectedKg,
      affectedReceiptCount: affectedReceiptIds.length,
    );
  }

  /// Tổng hợp toàn bộ số liệu trong 1 ngày
  static DailySummary calculateDailySummary({
    required String dateKey,
    required List<PriceRound> allRounds,
    required List<PurchaseReceipt> allReceipts,
    required List<DepotSale> allDepotSales,
  }) {
    final activeReceipts = <PurchaseReceipt>[];
    int cancelledCount = 0;
    double totalKg = 0;
    int totalCapital = 0;
    int unpaidAmount = 0;
    int unpaidCount = 0;

    for (final r in allReceipts) {
      if (r.dateKey != dateKey) continue;
      if (r.isCancelled) {
        cancelledCount++;
        continue;
      }
      activeReceipts.add(r);
      totalKg += r.totalKg;
      totalCapital += r.totalAmount;
      if (!r.isPaid) {
        unpaidAmount += r.totalAmount;
        unpaidCount++;
      }
    }

    final latestRound = effectiveLatestRound(allRounds, dateKey);
    final dropImpact = calculateIntradayDropImpact(
      dayReceipts: activeReceipts,
      latestRound: latestRound,
    );

    int depotSaleCount = 0;
    double soldKg = 0;
    int revenue = 0;
    int extraCost = 0;
    for (final s in allDepotSales) {
      if (s.dateKey != dateKey) continue;
      depotSaleCount++;
      soldKg += s.totalKg;
      revenue += s.totalRevenue;
      extraCost += s.extraCost;
    }

    return DailySummary(
      dateKey: dateKey,
      latestRound: latestRound,
      totalPurchasedKg: totalKg,
      totalPurchaseCapital: totalCapital,
      activeReceiptCount: activeReceipts.length,
      cancelledReceiptCount: cancelledCount,
      unpaidAmount: unpaidAmount,
      unpaidCount: unpaidCount,
      dropImpact: dropImpact,
      depotSaleCount: depotSaleCount,
      depotSoldKg: soldKg,
      depotRevenue: revenue,
      depotExtraCost: extraCost,
    );
  }

  /// Tổng hợp toàn bộ số liệu trong 1 tháng (monthKey: yyyy-MM) với 1 lượt gom nhóm theo ngày O(N).
  static MonthlySummary calculateMonthlySummary({
    required String monthKey,
    required List<PriceRound> allRounds,
    required List<PurchaseReceipt> allReceipts,
    required List<DepotSale> allDepotSales,
  }) {
    final receiptsByDate = <String, List<PurchaseReceipt>>{};
    double totalKg = 0;
    int totalCapital = 0;
    int unpaidAmount = 0;
    int activeReceiptCount = 0;

    for (final r in allReceipts) {
      if (!r.dateKey.startsWith(monthKey) || r.isCancelled) continue;
      activeReceiptCount++;
      totalKg += r.totalKg;
      totalCapital += r.totalAmount;
      if (!r.isPaid) unpaidAmount += r.totalAmount;
      receiptsByDate.putIfAbsent(r.dateKey, () => []).add(r);
    }

    int totalRevenue = 0;
    int totalExtraCost = 0;
    int totalDepotSaleCount = 0;
    for (final s in allDepotSales) {
      if (!s.dateKey.startsWith(monthKey)) continue;
      totalDepotSaleCount++;
      totalRevenue += s.totalRevenue;
      totalExtraCost += s.extraCost;
    }

    int cumulativeDrop = 0;
    if (receiptsByDate.isNotEmpty) {
      final monthEndKey = '$monthKey-31';
      final relevantRounds = allRounds
          .where((r) => r.dateKey.compareTo(monthEndKey) <= 0)
          .toList()
        ..sort(_compareRounds);

      final sortedDates = receiptsByDate.keys.toList()..sort();
      int roundIdx = 0;
      PriceRound? latestEffective;

      for (final dateKey in sortedDates) {
        while (roundIdx < relevantRounds.length &&
            relevantRounds[roundIdx].dateKey.compareTo(dateKey) <= 0) {
          latestEffective = relevantRounds[roundIdx];
          roundIdx++;
        }
        cumulativeDrop += calculateIntradayDropImpact(
          dayReceipts: receiptsByDate[dateKey]!,
          latestRound: latestEffective,
        ).temporaryLoss;
      }
    }

    return MonthlySummary(
      monthKey: monthKey,
      totalPurchasedKg: totalKg,
      totalPurchaseCapital: totalCapital,
      activeReceiptCount: activeReceiptCount,
      unpaidAmount: unpaidAmount,
      totalDepotRevenue: totalRevenue,
      totalDepotExtraCost: totalExtraCost,
      totalDepotSaleCount: totalDepotSaleCount,
      realizedProfit: totalRevenue - totalCapital - totalExtraCost,
      cumulativeDropLoss: cumulativeDrop,
    );
  }

  /// Tính giá mua trung bình theo 1 loại mít trong danh sách phiếu
  static int averageBuyPriceForGrade({
    required List<PurchaseReceipt> receipts,
    required String gradeId,
  }) {
    double totalKg = 0;
    int totalMoney = 0;
    for (final r in receipts) {
      if (r.isCancelled) continue;
      for (final item in r.items) {
        if (item.gradeId == gradeId) {
          totalKg += item.kg;
          totalMoney += item.lineTotal;
        }
      }
    }
    if (totalKg <= 0) return 0;
    return (totalMoney / totalKg).round();
  }

  static PriceChartData _summarizeChartPoints(List<PriceRoundPoint> points) {
    if (points.isEmpty) {
      return const PriceChartData(points: [], highPrice: 0, lowPrice: 0);
    }
    int high = points.first.price;
    int low = points.first.price;
    for (final pt in points) {
      if (pt.price > high) high = pt.price;
      if (pt.price < low) low = pt.price;
    }
    return PriceChartData(points: points, highPrice: high, lowPrice: low);
  }

  /// Tạo chuỗi điểm biểu đồ giá theo ngày cho 1 loại mít (dateKey: yyyy-MM-dd)
  static PriceChartData buildDailyChartData({
    required List<PriceRound> allRounds,
    required String gradeId,
    required String dateKey,
  }) {
    final points = <PriceRoundPoint>[];
    final dayRounds = roundsForDate(allRounds, dateKey);
    for (final r in dayRounds) {
      final p = r.priceOf(gradeId);
      if (p > 0) {
        points.add(PriceRoundPoint(
          roundNumber: r.roundNumber,
          label: AppFormatters.formatTime(r.timestamp),
          price: p,
        ));
      }
    }
    return _summarizeChartPoints(points);
  }

  /// Tạo chuỗi điểm biểu đồ giá trung bình theo ngày trong tháng (monthKey: yyyy-MM)
  static PriceChartData buildMonthlyChartData({
    required List<PriceRound> allRounds,
    required String gradeId,
    required String monthKey,
  }) {
    final groupedByDate = <String, List<int>>{};
    for (final r in allRounds) {
      if (!r.dateKey.startsWith(monthKey)) continue;
      final p = r.priceOf(gradeId);
      if (p > 0) {
        groupedByDate.putIfAbsent(r.dateKey, () => []).add(p);
      }
    }
    final sortedDates = groupedByDate.keys.toList()..sort();
    final points = <PriceRoundPoint>[];
    int idx = 1;
    for (final dk in sortedDates) {
      final prices = groupedByDate[dk]!;
      final avg = (prices.reduce((a, b) => a + b) / prices.length).round();
      final dt = AppFormatters.parseDateKey(dk);
      points.add(PriceRoundPoint(
        roundNumber: idx++,
        label: AppFormatters.formatDayMonth(dt),
        price: avg,
      ));
    }
    return _summarizeChartPoints(points);
  }

  /// Giữ tương thích ngược với caller cũ; ưu tiên dùng buildDailyChartData / buildMonthlyChartData.
  static PriceChartData buildChartData({
    required List<PriceRound> allRounds,
    required String gradeId,
    required bool isMonthly,
    required String dateOrMonthKey,
  }) {
    return isMonthly
        ? buildMonthlyChartData(
            allRounds: allRounds,
            gradeId: gradeId,
            monthKey: dateOrMonthKey,
          )
        : buildDailyChartData(
            allRounds: allRounds,
            gradeId: gradeId,
            dateKey: dateOrMonthKey,
          );
  }
}
