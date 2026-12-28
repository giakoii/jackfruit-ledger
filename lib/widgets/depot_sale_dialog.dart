import 'package:flutter/material.dart';

import '../models/jackfruit_grade.dart';
import '../models/purchase_receipt.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class DepotSaleInputResult {
  final String depotName;
  final List<ReceiptLineItem> items;
  final int extraCost;
  final String note;

  const DepotSaleInputResult({
    required this.depotName,
    required this.items,
    required this.extraCost,
    required this.note,
  });
}

Future<DepotSaleInputResult?> showDepotSaleSheet({
  required BuildContext context,
  required List<JackfruitGrade> grades,
  required Map<String, double> purchasedKgByGrade,
  required Map<String, int> latestPriceByGrade,
  required int dayPurchaseCapital,
  required int alreadySoldRevenue,
  required int alreadyExtraCost,
}) {
  return showModalBottomSheet<DepotSaleInputResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _DepotSaleSheetBody(
      grades: grades,
      purchasedKgByGrade: purchasedKgByGrade,
      latestPriceByGrade: latestPriceByGrade,
      dayPurchaseCapital: dayPurchaseCapital,
      alreadySoldRevenue: alreadySoldRevenue,
      alreadyExtraCost: alreadyExtraCost,
    ),
  );
}

class _DepotRow {
  final JackfruitGrade grade;
  final TextEditingController kgCtrl;
  final TextEditingController priceCtrl;

  _DepotRow({
    required this.grade,
    required double initialKg,
    required int initialPrice,
  })  : kgCtrl = TextEditingController(
          text: AppFormatters.formatEditableKg(initialKg),
        ),
        priceCtrl = TextEditingController(
          text: initialPrice > 0 ? initialPrice.toString() : '',
        );

  void dispose() {
    kgCtrl.dispose();
    priceCtrl.dispose();
  }
}

class _DepotSaleSheetBody extends StatefulWidget {
  final List<JackfruitGrade> grades;
  final Map<String, double> purchasedKgByGrade;
  final Map<String, int> latestPriceByGrade;
  final int dayPurchaseCapital;
  final int alreadySoldRevenue;
  final int alreadyExtraCost;

  const _DepotSaleSheetBody({
    required this.grades,
    required this.purchasedKgByGrade,
    required this.latestPriceByGrade,
    required this.dayPurchaseCapital,
    required this.alreadySoldRevenue,
    required this.alreadyExtraCost,
  });

  @override
  State<_DepotSaleSheetBody> createState() => _DepotSaleSheetBodyState();
}

class _DepotSaleSheetBodyState extends State<_DepotSaleSheetBody> {
  final TextEditingController _depotCtrl = TextEditingController(text: 'Vựa lớn');
  final TextEditingController _extraCostCtrl = TextEditingController(text: '0');
  final TextEditingController _noteCtrl = TextEditingController();
  late final List<_DepotRow> _rows;

  @override
  void initState() {
    super.initState();
    _rows = widget.grades.map((g) {
      final kg = widget.purchasedKgByGrade[g.id] ?? 0;
      final buyPrice = widget.latestPriceByGrade[g.id] ?? 0;
      final suggestedSell = buyPrice > 0 ? buyPrice + 2000 : 0;
      return _DepotRow(
        grade: g,
        initialKg: kg,
        initialPrice: suggestedSell,
      );
    }).toList();
  }

  @override
  void dispose() {
    _depotCtrl.dispose();
    _extraCostCtrl.dispose();
    _noteCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  List<ReceiptLineItem> _buildItems() {
    final result = <ReceiptLineItem>[];
    for (final r in _rows) {
      final kg = AppFormatters.parseWeightKg(r.kgCtrl.text);
      final price = AppFormatters.parseNumber(r.priceCtrl.text).round();
      if (kg > 0 && price > 0) {
        result.add(
          ReceiptLineItem(
            gradeId: r.grade.id,
            gradeName: r.grade.name,
            kg: kg,
            unitPrice: price,
          ),
        );
      }
    }
    return result;
  }

  void _submit() {
    final items = _buildItems();
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập ít nhất 1 loại mít đã xuất bán cho vựa lớn.'),
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      DepotSaleInputResult(
        depotName: _depotCtrl.text.trim().isEmpty ? 'Vựa lớn' : _depotCtrl.text.trim(),
        items: items,
        extraCost: AppFormatters.parseNumber(_extraCostCtrl.text).round(),
        note: _noteCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final items = _buildItems();
    final tripRevenue = items.fold<int>(0, (s, e) => s + e.lineTotal);
    final tripKg = items.fold<double>(0, (s, e) => s + e.kg);
    final extraCost = AppFormatters.parseNumber(_extraCostCtrl.text).round();
    final projectedProfit = (widget.alreadySoldRevenue + tripRevenue) -
        widget.dayPurchaseCapital -
        (widget.alreadyExtraCost + extraCost);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.ivoryCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.dividerSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Chốt chuyến bán cho Vựa lớn',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Đã gợi ý sẵn số ký mua hôm nay — bạn nhập lại đúng số ký & giá vựa thu để tính lãi thực.',
              style: TextStyle(fontSize: 15, color: AppColors.mutedInk),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _depotCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên vựa lớn thu mua',
                hintText: 'VD: Vựa Út Tài',
              ),
            ),
            const SizedBox(height: 14),

            ..._rows.map((r) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.creamBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.grade.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.charcoalInk,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: r.kgCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              style: AppTheme.numberStyle(size: 18),
                              decoration: const InputDecoration(
                                fillColor: AppColors.ivoryCard,
                                labelText: 'Số kg bán',
                                suffixText: 'kg',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: r.priceCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              style: AppTheme.numberStyle(size: 18),
                              decoration: const InputDecoration(
                                fillColor: AppColors.ivoryCard,
                                labelText: 'Giá bán vựa',
                                suffixText: 'đ',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),

            TextField(
              controller: _extraCostCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              style: AppTheme.numberStyle(size: 18),
              decoration: const InputDecoration(
                labelText: 'Chi phí phụ (tiền xe, bốc vác...)',
                suffixText: 'đ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Ghi chú chuyến hàng (tùy chọn)',
                hintText: 'VD: Hao hụt 12kg do mít dạt',
              ),
            ),
            const SizedBox(height: 16),

            // Bảng dự tính Lãi/Lỗ thực ngay lúc nhập
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: projectedProfit >= 0 ? AppColors.emeraldBg : AppColors.terracottaBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tiền bán chuyến này:',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${AppFormatters.formatKg(tripKg)} • ${AppFormatters.formatMoney(tripRevenue)}',
                        style: AppTheme.numberStyle(size: 16, weight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Lãi/Lỗ thực cả ngày:',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        AppFormatters.formatMoney(projectedProfit, showPlus: true),
                        style: AppTheme.numberStyle(
                          size: 20,
                          weight: FontWeight.w900,
                          color: projectedProfit >= 0
                              ? AppColors.emerald
                              : AppColors.terracotta,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.local_shipping_rounded),
              label: const Text('Lưu Chuyến Chốt Bán Vựa Lớn'),
            ),
          ],
        ),
      ),
    );
  }
}
