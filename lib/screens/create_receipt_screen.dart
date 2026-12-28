import 'package:flutter/material.dart';

import '../models/jackfruit_grade.dart';
import '../models/purchase_receipt.dart';
import '../state/ledger_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/curved_hero_header.dart';
import 'dual_receipt_preview_screen.dart';

class _DraftLine {
  String gradeId;
  bool isPriceManuallyEdited = false;
  final TextEditingController kgCtrl;
  final TextEditingController priceCtrl;

  _DraftLine({
    required this.gradeId,
    required int initialPrice,
  })  : kgCtrl = TextEditingController(),
        priceCtrl = TextEditingController(
          text: initialPrice > 0 ? initialPrice.toString() : '',
        );

  void dispose() {
    kgCtrl.dispose();
    priceCtrl.dispose();
  }
}

class CreateReceiptScreen extends StatefulWidget {
  final LedgerStore store;

  const CreateReceiptScreen({super.key, required this.store});

  @override
  State<CreateReceiptScreen> createState() => _CreateReceiptScreenState();
}

class _CreateReceiptScreenState extends State<CreateReceiptScreen> {
  final TextEditingController _sellerCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final List<_DraftLine> _lines = [];
  bool _isPaid = true;

  String? _lastSyncedDateKey;
  String? _lastSyncedRoundId;
  bool? _lastCanEditUnitPrice;

  @override
  void initState() {
    super.initState();
    _syncTrackingSnapshot();
    _addLine();
    widget.store.addListener(_onStoreChanged);
  }

  @override
  void didUpdateWidget(covariant CreateReceiptScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_onStoreChanged);
      widget.store.addListener(_onStoreChanged);
      _onStoreChanged();
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStoreChanged);
    _sellerCtrl.dispose();
    _noteCtrl.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  void _syncTrackingSnapshot() {
    final dateKey = widget.store.selectedDateKey;
    _lastSyncedDateKey = dateKey;
    _lastSyncedRoundId = widget.store.getLatestRoundForDate(dateKey)?.id;
    _lastCanEditUnitPrice = widget.store.canEditUnitPrice;
  }

  void _onStoreChanged() {
    if (!mounted) return;
    final grades = widget.store.data.grades;
    final dateKey = widget.store.selectedDateKey;
    final latestRound = widget.store.getLatestRoundForDate(dateKey);
    final roundId = latestRound?.id;
    final canEdit = widget.store.canEditUnitPrice;

    final contextChanged = dateKey != _lastSyncedDateKey ||
        roundId != _lastSyncedRoundId ||
        canEdit != _lastCanEditUnitPrice;

    bool changedAnyLine = false;
    if (grades.isNotEmpty) {
      for (final line in _lines) {
        final gradeStillExists = grades.any((g) => g.id == line.gradeId);
        if (!gradeStillExists) {
          line.gradeId = grades.first.id;
          line.isPriceManuallyEdited = false;
          changedAnyLine = true;
        }
        final shouldAutoSyncPrice =
            !canEdit || (contextChanged && !line.isPriceManuallyEdited);
        if (shouldAutoSyncPrice || !gradeStillExists) {
          final latestPrice = latestRound?.priceOf(line.gradeId) ?? 0;
          final nextText = latestPrice > 0 ? latestPrice.toString() : '';
          if (line.priceCtrl.text != nextText) {
            line.priceCtrl.text = nextText;
            changedAnyLine = true;
          }
        }
      }
    }

    _lastSyncedDateKey = dateKey;
    _lastSyncedRoundId = roundId;
    _lastCanEditUnitPrice = canEdit;

    if (contextChanged || changedAnyLine) {
      setState(() {});
    }
  }

  void _addLine() {
    final grades = widget.store.data.grades;
    if (grades.isEmpty) return;

    // Ưu tiên gợi ý loại mít chưa có trong phiếu hiện tại
    final usedIds = _lines.map((e) => e.gradeId).toSet();
    final nextGrade = grades.firstWhere(
      (g) => !usedIds.contains(g.id),
      orElse: () => grades.first,
    );
    final latestRound = widget.store.getLatestRoundForDate(widget.store.selectedDateKey);
    final price = latestRound?.priceOf(nextGrade.id) ?? 0;

    setState(() {
      _lines.add(_DraftLine(gradeId: nextGrade.id, initialPrice: price));
    });
  }

  void _removeLine(int index) {
    if (_lines.length <= 1) return;
    setState(() {
      final removed = _lines.removeAt(index);
      removed.dispose();
    });
  }

  void _onGradeChanged(_DraftLine line, String newGradeId) {
    final latestRound = widget.store.getLatestRoundForDate(widget.store.selectedDateKey);
    final price = latestRound?.priceOf(newGradeId) ?? 0;
    setState(() {
      line.gradeId = newGradeId;
      line.isPriceManuallyEdited = false;
      line.priceCtrl.text = price > 0 ? price.toString() : '';
    });
  }

  void _resetForm() {
    for (final line in _lines) {
      line.dispose();
    }
    _lines.clear();
    _sellerCtrl.clear();
    _noteCtrl.clear();
    _isPaid = true;
    _syncTrackingSnapshot();
    _addLine();
  }

  List<ReceiptLineItem> _collectValidItems() {
    final gradeMap = {for (final g in widget.store.data.grades) g.id: g};
    final result = <ReceiptLineItem>[];
    for (final line in _lines) {
      final kg = AppFormatters.parseWeightKg(line.kgCtrl.text);
      final price = AppFormatters.parseNumber(line.priceCtrl.text).round();
      if (kg > 0 && price > 0) {
        final grade = gradeMap[line.gradeId];
        result.add(
          ReceiptLineItem(
            gradeId: line.gradeId,
            gradeName: grade?.name ?? 'Loại mít',
            kg: kg,
            unitPrice: price,
          ),
        );
      }
    }
    return result;
  }

  Future<void> _saveAndOpenDualReceipt() async {
    final items = _collectValidItems();
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng nhập Số ký (kg) và Đơn giá cho ít nhất 1 loại mít.',
            style: TextStyle(fontSize: 15),
          ),
          backgroundColor: AppColors.terracotta,
        ),
      );
      return;
    }

    final receipt = await widget.store.createReceipt(
      dateKey: widget.store.selectedDateKey,
      sellerName: _sellerCtrl.text.trim(),
      items: items,
      isPaid: _isPaid,
      note: _noteCtrl.text.trim(),
    );

    _resetForm();

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DualReceiptPreviewScreen(
          store: widget.store,
          receiptId: receipt.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateKey = widget.store.selectedDateKey;
    final latestRound = widget.store.getLatestRoundForDate(dateKey);
    final nextCode = widget.store.previewNextReceiptCode(dateKey);
    final grades = widget.store.data.grades;
    final canEditUnitPrice = widget.store.canEditUnitPrice;

    final validItems = _collectValidItems();
    final totalKg = validItems.fold<double>(0, (s, e) => s + e.kg);
    final totalMoney = validItems.fold<int>(0, (s, e) => s + e.lineTotal);

    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Curved Header
                  CurvedHeroHeader(
                    bottomPadding: 54,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cân Mua & Lập Phiếu',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(41),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Giá Đợt ${latestRound?.roundNumber ?? 1} (${latestRound != null ? AppFormatters.formatTime(latestRound.timestamp) : '--:--'})  |  $nextCode',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2. Overlapping Seller Selection Card
                  Transform.translate(
                    offset: const Offset(0, -34),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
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
                              'Thông tin nhà vườn / Tiểu thương',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.charcoalInk,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _sellerCtrl,
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Nhập tên người bán (VD: Chú Ba)...',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            if (widget.store.data.recentSellers.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: widget.store.data.recentSellers.map((name) {
                                    final isSelected =
                                        _sellerCtrl.text.trim() == name;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        selected: isSelected,
                                        selectedColor: AppColors.mossDark,
                                        backgroundColor: AppColors.creamBg,
                                        labelStyle: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.charcoalInk,
                                        ),
                                        label: Text(name),
                                        onSelected: (_) {
                                          setState(() => _sellerCtrl.text = name);
                                        },
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 3. Chi tiết cân mít
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Chi tiết cân mít',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: AppColors.charcoalInk,
                          ),
                        ),
                        if (!canEditUnitPrice)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.amberBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Khóa đơn giá theo đợt',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.amberGold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  ...List.generate(_lines.length, (idx) {
                    final line = _lines[idx];
                    final kg = AppFormatters.parseWeightKg(line.kgCtrl.text);
                    final price = AppFormatters.parseNumber(line.priceCtrl.text).round();
                    final lineTotal = (kg * price).round();

                    // Bảo vệ nếu gradeId cũ vừa bị xóa khỏi danh mục
                    final validGradeId = grades.any((g) => g.id == line.gradeId)
                        ? line.gradeId
                        : (grades.isNotEmpty ? grades.first.id : '');

                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.ivoryCard,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: validGradeId.isEmpty ? null : validGradeId,
                                    decoration: const InputDecoration(
                                      labelText: 'Loại mít',
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.charcoalInk,
                                    ),
                                    items: grades.map((JackfruitGrade g) {
                                      return DropdownMenuItem<String>(
                                        value: g.id,
                                        child: Text(g.name),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) _onGradeChanged(line, val);
                                    },
                                  ),
                                ),
                                if (_lines.length > 1) ...[
                                  const SizedBox(width: 8),
                                  IconButton(
                                    onPressed: () => _removeLine(idx),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.terracotta,
                                      size: 28,
                                    ),
                                    tooltip: 'Xóa dòng này',
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: line.kgCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                    style: AppTheme.numberStyle(size: 22),
                                    decoration: const InputDecoration(
                                      labelText: 'Số ký (kg)',
                                      hintText: '0',
                                      suffixText: 'kg',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: line.priceCtrl,
                                    enabled: canEditUnitPrice,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) {
                                      line.isPriceManuallyEdited = true;
                                      setState(() {});
                                    },
                                    style: AppTheme.numberStyle(
                                      size: 21,
                                      color: canEditUnitPrice
                                          ? AppColors.charcoalInk
                                          : AppColors.mutedInk,
                                    ),
                                    decoration: InputDecoration(
                                      labelText: 'Đơn giá',
                                      hintText: '0',
                                      suffixText: 'đ',
                                      fillColor: canEditUnitPrice
                                          ? AppColors.creamBg
                                          : AppColors.creamTint,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.mossSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Thành tiền dòng này:',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.mossDark,
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.formatMoney(lineTotal),
                                    style: AppTheme.numberStyle(
                                      size: 19,
                                      weight: FontWeight.w900,
                                      color: AppColors.mossDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                  // Nút thêm loại mít vào phiếu
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: OutlinedButton.icon(
                      onPressed: _addLine,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.amberGold,
                        side: const BorderSide(
                          color: AppColors.amberGold,
                          width: 1.8,
                        ),
                        backgroundColor: AppColors.amberBg.withAlpha(128),
                        minimumSize: const Size(double.infinity, 54),
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
                      label: const Text(
                        '+ Thêm loại mít vào phiếu này',
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 4. Trạng thái thanh toán & Ghi chú
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.ivoryCard,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Trạng thái thanh toán',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _PaymentOptionButton(
                                  label: 'Đã trả tiền mặt',
                                  icon: Icons.payments_rounded,
                                  selected: _isPaid,
                                  activeColor: AppColors.mossDark,
                                  onTap: () => setState(() => _isPaid = true),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _PaymentOptionButton(
                                  label: 'Ghi sổ / Chưa trả',
                                  icon: Icons.edit_note_rounded,
                                  selected: !_isPaid,
                                  activeColor: AppColors.amberGold,
                                  onTap: () => setState(() => _isPaid = false),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _noteCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Ghi chú nội bộ trên Liên 2 (tùy chọn)',
                              hintText: 'VD: Đã trừ bì 5kg, trả trước 2 triệu...',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 5. Sticky Bottom Checkout Panel
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            decoration: BoxDecoration(
              color: AppColors.ivoryCard,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: AppColors.dockShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tổng: ${AppFormatters.formatKg(totalKg)}',
                      style: AppTheme.numberStyle(
                        size: 17,
                        weight: FontWeight.w700,
                        color: AppColors.mutedInk,
                      ),
                    ),
                    Text(
                      AppFormatters.formatMoney(totalMoney),
                      style: AppTheme.numberStyle(
                        size: 24,
                        weight: FontWeight.w900,
                        color: AppColors.mossDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _saveAndOpenDualReceipt,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 56),
                  ),
                  icon: const Icon(Icons.receipt_long_rounded, size: 24),
                  label: const Text('Lưu & Xuất 2 Phiếu Hóa Đơn'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentOptionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _PaymentOptionButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? activeColor : AppColors.creamBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? activeColor : AppColors.dividerSoft,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? Colors.white : AppColors.mutedInk,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.charcoalInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
