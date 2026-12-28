import 'package:flutter/material.dart';

import '../models/depot_sale.dart';
import '../models/purchase_receipt.dart';
import '../services/ledger_calculator.dart';
import '../state/ledger_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/curved_hero_header.dart';
import '../widgets/depot_sale_dialog.dart';
import '../widgets/price_trend_chart.dart';
import 'dual_receipt_preview_screen.dart';

class AnalyticsScreen extends StatefulWidget {
  final LedgerStore store;

  const AnalyticsScreen({super.key, required this.store});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool _isMonthly = false;
  String? _selectedChartGradeId;

  Future<void> _openDepotSaleForm(DailySummary daily) async {
    final dateKey = widget.store.selectedDateKey;
    final dayReceipts = widget.store.data.receipts
        .where((r) => r.dateKey == dateKey && !r.isCancelled)
        .toList();

    final kgByGrade = <String, double>{};
    for (final r in dayReceipts) {
      for (final item in r.items) {
        kgByGrade[item.gradeId] = (kgByGrade[item.gradeId] ?? 0) + item.kg;
      }
    }

    final latestRound = widget.store.getLatestRoundForDate(dateKey);
    final latestPrices = <String, int>{};
    for (final g in widget.store.data.grades) {
      latestPrices[g.id] = latestRound?.priceOf(g.id) ?? 0;
    }

    final res = await showDepotSaleSheet(
      context: context,
      grades: widget.store.data.grades,
      purchasedKgByGrade: kgByGrade,
      latestPriceByGrade: latestPrices,
      dayPurchaseCapital: daily.totalPurchaseCapital,
      alreadySoldRevenue: daily.depotRevenue,
      alreadyExtraCost: daily.depotExtraCost,
    );
    if (res == null) return;

    await widget.store.addDepotSale(
      dateKey: dateKey,
      depotName: res.depotName,
      items: res.items,
      extraCost: res.extraCost,
      note: res.note,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã lưu chuyến chốt bán cho vựa lớn và cập nhật lãi/lỗ thực.'),
        backgroundColor: AppColors.emerald,
      ),
    );
  }

  Future<void> _confirmDeleteDepotSale(DepotSale sale) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.ivoryCard,
        title: const Text('Xóa chuyến chốt bán này?'),
        content: Text(
          'Xóa chuyến bán cho ${sale.depotName} (${AppFormatters.formatMoney(sale.totalRevenue)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.terracotta,
              minimumSize: const Size(90, 44),
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.store.deleteDepotSale(sale.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final dateKey = store.selectedDateKey;
    final monthKey = AppFormatters.toMonthKey(store.selectedDate);
    final daily = store.getDailySummary(dateKey);
    final monthly = _isMonthly ? store.getMonthlySummary(monthKey) : null;
    final grades = store.data.grades;

    final chartGradeId = (_selectedChartGradeId != null &&
            grades.any((g) => g.id == _selectedChartGradeId))
        ? _selectedChartGradeId!
        : (grades.isNotEmpty ? grades.first.id : '');

    final selectedGrade = grades.isNotEmpty
        ? grades.firstWhere((g) => g.id == chartGradeId, orElse: () => grades.first)
        : null;

    final chartData = _isMonthly
        ? LedgerCalculator.buildMonthlyChartData(
            allRounds: store.data.priceRounds,
            gradeId: chartGradeId,
            monthKey: monthKey,
          )
        : LedgerCalculator.buildDailyChartData(
            allRounds: store.data.priceRounds,
            gradeId: chartGradeId,
            dateKey: dateKey,
          );

    final scopedReceipts = store.data.receipts
        .where((r) => _isMonthly
            ? r.dateKey.startsWith(monthKey)
            : r.dateKey == dateKey)
        .toList();

    final dayDepotSales = store.data.depotSales
        .where((s) => _isMonthly
            ? s.dateKey.startsWith(monthKey)
            : s.dateKey == dateKey)
        .toList();

    final avgPriceSelectedGrade = LedgerCalculator.averageBuyPriceForGrade(
      receipts: scopedReceipts,
      gradeId: chartGradeId,
    );

    final realizedProfit = monthly != null ? monthly.realizedProfit : daily.realizedProfit;
    final revenue = monthly != null ? monthly.totalDepotRevenue : daily.depotRevenue;
    final capital = monthly != null ? monthly.totalPurchaseCapital : daily.totalPurchaseCapital;
    final extraCost = monthly != null ? monthly.totalDepotExtraCost : daily.depotExtraCost;
    final dropLoss = monthly != null
        ? monthly.cumulativeDropLoss
        : daily.dropImpact.temporaryLoss;
    final hasAnyDepotSale = monthly != null
        ? monthly.totalDepotSaleCount > 0
        : daily.hasDepotSale;
    final totalPurchasedKg =
        monthly != null ? monthly.totalPurchasedKg : daily.totalPurchasedKg;
    final activeReceiptCount =
        monthly != null ? monthly.activeReceiptCount : daily.activeReceiptCount;
    final unpaidAmount = monthly != null ? monthly.unpaidAmount : daily.unpaidAmount;

    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Curved Deep Moss Header + Segmented Toggle
            CurvedHeroHeader(
              bottomPadding: 64,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thống Kê Lời / Lỗ',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(36),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _SegmentPill(
                            label: AppFormatters.formatDateLabel(store.selectedDate),
                            active: !_isMonthly,
                            onTap: () => setState(() => _isMonthly = false),
                          ),
                        ),
                        Expanded(
                          child: _SegmentPill(
                            label: AppFormatters.formatMonthLabel(monthKey),
                            active: _isMonthly,
                            onTap: () => setState(() => _isMonthly = true),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Overlapping Profit / Loss Comparison Card
            Transform.translate(
              offset: const Offset(0, -44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.ivoryCard,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Zone A: Realized Profit/Loss (Chốt bán vựa lớn)
                      Text(
                        _isMonthly
                            ? 'Lãi / Lỗ thực trong ${AppFormatters.formatMonthLabel(monthKey)}'
                            : 'Lãi thực chốt chuyến (Bán vựa lớn)',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        hasAnyDepotSale
                            ? AppFormatters.formatMoney(realizedProfit, showPlus: true)
                            : 'Chưa chốt bán vựa lớn',
                        style: AppTheme.numberStyle(
                          size: hasAnyDepotSale ? 30 : 22,
                          weight: FontWeight.w900,
                          color: !hasAnyDepotSale
                              ? AppColors.amberGold
                              : (realizedProfit >= 0
                                  ? AppColors.emerald
                                  : AppColors.terracotta),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Bán vựa: ${AppFormatters.formatMoney(revenue)}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoalInk,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                          Text(
                            'Vốn mua: ${AppFormatters.formatMoney(capital)}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.mutedInk,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                          if (extraCost > 0)
                            Text(
                              'Chi phí phụ: ${AppFormatters.formatMoney(extraCost)}',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.amberGold,
                                fontFeatures: AppTheme.tabularNums,
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 14),
                      // Zone B: Intraday Price Drop Temporary Loss
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: dropLoss < 0
                              ? AppColors.terracottaBg
                              : AppColors.emeraldBg,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  dropLoss < 0
                                      ? Icons.trending_down_rounded
                                      : Icons.check_circle_rounded,
                                  color: dropLoss < 0
                                      ? AppColors.terracotta
                                      : AppColors.emerald,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _isMonthly
                                        ? 'Tổng tạm lỗ do giá tụt giữa ngày (cả tháng)'
                                        : 'Lỗ tạm tính do giá tụt trong ngày',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: dropLoss < 0
                                          ? AppColors.terracotta
                                          : AppColors.emerald,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              dropLoss < 0
                                  ? AppFormatters.formatMoney(dropLoss)
                                  : '0 đ (An toàn)',
                              style: AppTheme.numberStyle(
                                size: 22,
                                weight: FontWeight.w900,
                                color: dropLoss < 0
                                    ? AppColors.terracotta
                                    : AppColors.emerald,
                              ),
                            ),
                            if (!_isMonthly && daily.dropImpact.hasLoss) ...[
                              const SizedBox(height: 3),
                              Text(
                                '${AppFormatters.formatKg(daily.dropImpact.affectedKg)} đã mua giá cao hơn đợt mới nhất (so sánh trực tiếp trước khi chốt vựa lớn)',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.charcoalInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 3. Quick Action Banner: Chốt chuyến bán vựa lớn
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppColors.cardShadow,
                  border: const Border(
                    left: BorderSide(color: AppColors.amberGold, width: 5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Chốt chuyến bán cho vựa lớn (${AppFormatters.formatDateLabel(store.selectedDate)})',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.charcoalInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      daily.hasDepotSale
                          ? 'Đã chốt ${daily.depotSaleCount} chuyến • ${AppFormatters.formatKg(daily.depotSoldKg)} • Doanh thu ${AppFormatters.formatMoney(daily.depotRevenue)}'
                          : 'Nhập số ký và giá xuất bán vựa lớn để tính lãi/lỗ thực cuối ngày.',
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: AppColors.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => _openDepotSaleForm(daily),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.amberGold,
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      icon: const Icon(Icons.add_business_rounded),
                      label: const Text('+ Nhập giá chốt bán vựa lớn'),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Interactive Price Trend Chart Card
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isMonthly
                          ? 'Biểu đồ giá trung bình trong tháng'
                          : 'Biểu đồ biến động giá trong ngày',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppColors.charcoalInk,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: grades.map((g) {
                          final selected = g.id == chartGradeId;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: selected,
                              selectedColor: AppColors.mossDark,
                              backgroundColor: AppColors.creamBg,
                              labelStyle: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : AppColors.charcoalInk,
                              ),
                              label: Text(g.name),
                              onSelected: (_) =>
                                  setState(() => _selectedChartGradeId = g.id),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    PriceTrendChart(
                      data: chartData,
                      lineColor: selectedGrade != null
                          ? Color(selectedGrade.colorValue)
                          : AppColors.mossDark,
                    ),
                  ],
                ),
              ),
            ),

            // 5. 2x2 Quick Ledger Summary Grid
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tổng hợp nhanh',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            label: 'Tổng sản lượng mua',
                            value: AppFormatters.formatKg(totalPurchasedKg),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatTile(
                            label: 'Số phiếu hợp lệ',
                            value: '$activeReceiptCount phiếu',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            label: 'Giá mua TB (${selectedGrade?.shortCode ?? ''})',
                            value: avgPriceSelectedGrade > 0
                                ? '${AppFormatters.formatMoney(avgPriceSelectedGrade)}/kg'
                                : '--',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatTile(
                            label: 'Công nợ chưa trả',
                            value: AppFormatters.formatMoney(unpaidAmount),
                            valueColor: unpaidAmount > 0
                                ? AppColors.amberGold
                                : AppColors.emerald,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 6. Danh sách các chuyến đã chốt bán vựa lớn
            if (dayDepotSales.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chuyến đã bán vựa lớn (${dayDepotSales.length})',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...dayDepotSales.map((sale) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.ivoryCard,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${sale.depotName} • ${AppFormatters.formatDateTime(sale.timestamp)}',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${AppFormatters.formatKg(sale.totalKg)} • Thu: ${AppFormatters.formatMoney(sale.totalRevenue)}${sale.extraCost > 0 ? ' • Phí: ${AppFormatters.formatMoney(sale.extraCost)}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.mutedInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => _confirmDeleteDepotSale(sale),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.terracotta,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),

            // 7. Lịch sử phiếu cân (mở lại xuất 2 liên hoặc xem phiếu hủy)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Danh sách phiếu cân (${scopedReceipts.length})',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (scopedReceipts.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.ivoryCard,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Text(
                        'Chưa có phiếu cân nào trong khoảng thời gian này.',
                        style: TextStyle(fontSize: 15.5, color: AppColors.mutedInk),
                      ),
                    )
                  else
                    ...scopedReceipts.map((PurchaseReceipt r) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: r.isCancelled
                              ? AppColors.terracottaBg
                              : AppColors.ivoryCard,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DualReceiptPreviewScreen(
                                  store: store,
                                  receiptId: r.id,
                                ),
                              ),
                            );
                          },
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${r.sellerName}  (${r.code})',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    decoration: r.isCancelled
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                              Text(
                                AppFormatters.formatMoney(r.totalAmount),
                                style: AppTheme.numberStyle(
                                  size: 17,
                                  color: r.isCancelled
                                      ? AppColors.terracotta
                                      : AppColors.mossDark,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              r.isCancelled
                                  ? 'ĐÃ HỦY (${r.createdByName}): ${r.cancelReason}'
                                  : '${AppFormatters.formatDateTime(r.timestamp)} • ${AppFormatters.formatKg(r.totalKg)} • ${r.isPaid ? 'Đã trả' : 'Còn nợ'} • Lập bởi: ${r.createdByName}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: r.isCancelled
                                    ? AppColors.terracotta
                                    : AppColors.mutedInk,
                              ),
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.ivoryCard : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: active ? AppColors.mossDark : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _StatTile({
    required this.label,
    required this.value,
    this.valueColor = AppColors.charcoalInk,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.creamBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.mutedInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTheme.numberStyle(
              size: 18,
              weight: FontWeight.w900,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
