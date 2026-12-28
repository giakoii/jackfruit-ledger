import 'package:flutter/material.dart';

import '../models/jackfruit_grade.dart';
import '../models/price_round.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class PriceRoundInputResult {
  final Map<String, int> pricesByGradeId;
  final String note;

  const PriceRoundInputResult({
    required this.pricesByGradeId,
    required this.note,
  });
}

Future<PriceRoundInputResult?> showPriceRoundSheet({
  required BuildContext context,
  required List<JackfruitGrade> grades,
  required PriceRound? previousRound,
  required int nextRoundNumber,
}) {
  return showModalBottomSheet<PriceRoundInputResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _PriceRoundSheetBody(
      grades: grades,
      previousRound: previousRound,
      nextRoundNumber: nextRoundNumber,
    ),
  );
}

class _PriceRoundSheetBody extends StatefulWidget {
  final List<JackfruitGrade> grades;
  final PriceRound? previousRound;
  final int nextRoundNumber;

  const _PriceRoundSheetBody({
    required this.grades,
    required this.previousRound,
    required this.nextRoundNumber,
  });

  @override
  State<_PriceRoundSheetBody> createState() => _PriceRoundSheetBodyState();
}

class _PriceRoundSheetBodyState extends State<_PriceRoundSheetBody> {
  final Map<String, TextEditingController> _controllers = {};
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final g in widget.grades) {
      final prev = widget.previousRound?.priceOf(g.id) ?? 0;
      _controllers[g.id] = TextEditingController(
        text: prev > 0 ? prev.toString() : '',
      );
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _noteCtrl.dispose();
    super.dispose();
  }

  void _adjustAll(int delta) {
    setState(() {
      for (final g in widget.grades) {
        final ctrl = _controllers[g.id]!;
        final current = AppFormatters.parseNumber(ctrl.text).round();
        if (current > 0) {
          final nextVal = (current + delta).clamp(0, 999000);
          ctrl.text = nextVal.toString();
        }
      }
    });
  }

  void _submit() {
    final map = <String, int>{};
    for (final g in widget.grades) {
      final val = AppFormatters.parseNumber(_controllers[g.id]!.text).round();
      map[g.id] = val;
    }
    Navigator.of(context).pop(
      PriceRoundInputResult(
        pricesByGradeId: map,
        note: _noteCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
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
              'Cập nhật Đợt giá ${widget.nextRoundNumber}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Đã điền sẵn giá đợt trước — chỉ cần sửa loại mít thay đổi (đ/kg).',
              style: TextStyle(fontSize: 15, color: AppColors.mutedInk),
            ),
            const SizedBox(height: 12),

            // Nút tăng/giảm nhanh tất cả loại mít
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _adjustAll(-1000),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.terracotta,
                      side: const BorderSide(color: AppColors.terracotta),
                      minimumSize: const Size(0, 44),
                    ),
                    child: const Text('Giảm tất cả 1.000 đ'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _adjustAll(1000),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.emerald,
                      side: const BorderSide(color: AppColors.emerald),
                      minimumSize: const Size(0, 44),
                    ),
                    child: const Text('Tăng tất cả 1.000 đ'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            ...widget.grades.map((g) {
              final prev = widget.previousRound?.priceOf(g.id) ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Color(g.colorValue),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.charcoalInk,
                            ),
                          ),
                          if (prev > 0)
                            Text(
                              'Trước: ${AppFormatters.formatMoney(prev)}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.mutedInk,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: TextField(
                        controller: _controllers[g.id],
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        style: AppTheme.numberStyle(size: 20),
                        decoration: const InputDecoration(
                          suffixText: 'đ',
                          hintText: '0',
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 4),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Ghi chú đợt giá (tùy chọn)',
                hintText: 'VD: Vựa lớn báo hạ giá buổi chiều',
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check_circle_rounded),
              label: Text('Lưu Bảng Giá Đợt ${widget.nextRoundNumber}'),
            ),
          ],
        ),
      ),
    );
  }
}
