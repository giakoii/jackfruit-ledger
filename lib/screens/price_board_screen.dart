import 'package:flutter/material.dart';

import '../models/purchase_receipt.dart';
import '../services/ledger_calculator.dart';
import '../services/shift_transfer_service.dart';
import '../state/ledger_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/curved_hero_header.dart';
import '../widgets/firebase_auth_dialog.dart';
import '../widgets/price_round_dialog.dart';
import '../widgets/sync_status_badge.dart';
import 'dual_receipt_preview_screen.dart';

class PriceBoardScreen extends StatelessWidget {
  final LedgerStore store;
  final VoidCallback onQuickCreateReceipt;

  const PriceBoardScreen({
    super.key,
    required this.store,
    required this.onQuickCreateReceipt,
  });

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: store.selectedDate,
      firstDate: DateTime(2023),
      lastDate: DateTime(2035),
      helpText: 'Chọn ngày xem sổ mít',
      cancelText: 'Hủy',
      confirmText: 'Xem ngày này',
    );
    if (picked != null) {
      store.setSelectedDate(picked);
    }
  }

  Future<void> _openUpdatePriceRound(BuildContext context) async {
    final dateKey = store.selectedDateKey;
    final dayRounds = LedgerCalculator.roundsForDate(store.data.priceRounds, dateKey);
    final prevRound = store.getLatestRoundForDate(dateKey);
    final nextNum = dayRounds.isEmpty ? 1 : (dayRounds.last.roundNumber + 1);

    final res = await showPriceRoundSheet(
      context: context,
      grades: store.data.grades,
      previousRound: prevRound,
      nextRoundNumber: nextNum,
    );
    if (res == null) return;

    await store.addPriceRound(
      dateKey: dateKey,
      pricesByGradeId: res.pricesByGradeId,
      note: res.note,
    );

    if (!context.mounted) return;
    final summary = store.getDailySummary(dateKey);
    final msg = (store.isOwner && summary.dropImpact.hasLoss)
        ? 'Đã lưu Đợt $nextNum — Cảnh báo tạm lỗ ${AppFormatters.formatMoney(summary.dropImpact.temporaryLoss)} trên ${AppFormatters.formatKg(summary.dropImpact.affectedKg)}'
        : 'Đã cập nhật Bảng giá Đợt $nextNum thành công.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 15)),
        backgroundColor: (store.isOwner && summary.dropImpact.hasLoss)
            ? AppColors.terracotta
            : AppColors.mossDark,
      ),
    );
  }

  Future<void> _staffImportPriceHandover(BuildContext context) async {
    try {
      final packet = await ShiftTransferService.pickPriceHandover();
      if (packet == null) return;
      await store.applyPriceHandover(packet);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã nạp bảng giá mới từ Chủ vựa (${packet.grades.length} loại mít).',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không nạp được file: $e'),
          backgroundColor: AppColors.terracotta,
        ),
      );
    }
  }

  Future<void> _staffExportShiftClosing(BuildContext context) async {
    try {
      await ShiftTransferService.exportShiftClosing(
        data: store.data,
        dateKey: store.selectedDateKey,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi xuất chốt ca: $e'),
          backgroundColor: AppColors.terracotta,
        ),
      );
    }
  }

  void _openTodayReceiptsForStaff(BuildContext context, List<PurchaseReceipt> todayReceipts) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.ivoryCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.72,
        ),
        child: Column(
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
              'Phiếu cân hôm nay (${todayReceipts.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Chạm vào phiếu để in lại 2 liên hoặc đánh dấu hủy kèm lý do.',
              style: TextStyle(fontSize: 15, color: AppColors.mutedInk),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: todayReceipts.isEmpty
                  ? const Center(
                      child: Text(
                        'Chưa có phiếu nào trong hôm nay',
                        style: TextStyle(fontSize: 16, color: AppColors.mutedInk),
                      ),
                    )
                  : ListView.separated(
                      itemCount: todayReceipts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final r = todayReceipts[idx];
                        return InkWell(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DualReceiptPreviewScreen(
                                  store: store,
                                  receiptId: r.id,
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: r.isCancelled
                                  ? AppColors.terracottaBg
                                  : AppColors.creamBg,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${r.sellerName} • ${r.code}',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          decoration: r.isCancelled
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        r.isCancelled
                                            ? 'ĐÃ HỦY: ${r.cancelReason}'
                                            : '${AppFormatters.formatTime(r.timestamp)} • ${AppFormatters.formatKg(r.totalKg)}',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: r.isCancelled
                                              ? AppColors.terracotta
                                              : AppColors.mutedInk,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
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
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateKey = store.selectedDateKey;
    final board = store.getSelectedDatePriceBoard();
    final summary = store.getDailySummary(dateKey);
    final latestRound = summary.latestRound;
    final isOwner = store.isOwner;
    final todayReceipts =
        store.data.receipts.where((r) => r.dateKey == dateKey).toList();

    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // 1. Curved Deep Moss Green Hero Header
              SliverToBoxAdapter(
                child: CurvedHeroHeader(
                  bottomPadding: isOwner ? 68 : 28,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isOwner ? 'Sổ Mít' : 'Sổ Mít (Nhân viên)',
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SyncStatusBadge(
                                  state: store.syncState,
                                  message: store.syncMessage,
                                  onTap: () => showFirebaseAuthSheet(
                                    context: context,
                                    store: store,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Nút chọn ngày (Nhân viên chỉ xem Hôm nay để không xem sổ ngày cũ)
                          InkWell(
                            onTap: isOwner ? () => _pickDate(context) : null,
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(41),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 17,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    AppFormatters.formatDateLabel(store.selectedDate),
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Nút cập nhật đợt giá mới (hiện khi là Chủ hoặc Nhân viên được Chủ bật quyền)
                      if (store.canUpdatePrice)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _openUpdatePriceRound(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.amberGold,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.add_chart_rounded, size: 22),
                            label: const Text(
                              '+ Cập nhật đợt giá mới trong ngày',
                              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 2. Overlapping Elevated Summary Card (CHỈ CHỦ VỰA MỚI THẤY TẠM LỖ / VỐN / LÃI)
              if (isOwner)
                SliverToBoxAdapter(
                  child: Transform.translate(
                    offset: const Offset(0, -48),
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
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Cảnh báo tụt giá & Tạm lỗ giữa ngày
                            if (summary.dropImpact.hasLoss)
                              Container(
                                padding: const EdgeInsets.all(14),
                                margin: const EdgeInsets.only(bottom: 14),
                                decoration: BoxDecoration(
                                  color: AppColors.terracottaBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.warning_amber_rounded,
                                          color: AppColors.terracotta,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Cảnh báo tụt giá Đợt ${latestRound?.roundNumber ?? 1} (${latestRound != null ? AppFormatters.formatTime(latestRound.timestamp) : '--:--'})',
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.terracotta,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Tạm lỗ: ${AppFormatters.formatMoney(summary.dropImpact.temporaryLoss)}',
                                      style: AppTheme.numberStyle(
                                        size: 23,
                                        weight: FontWeight.w900,
                                        color: AppColors.terracotta,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Tính trên ${AppFormatters.formatKg(summary.dropImpact.affectedKg)} (${summary.dropImpact.affectedReceiptCount} phiếu) đã mua giá cao hơn trước đó',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.charcoalInk,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                margin: const EdgeInsets.only(bottom: 14),
                                decoration: BoxDecoration(
                                  color: AppColors.emeraldBg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.verified_rounded,
                                      color: AppColors.emerald,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Chưa phát sinh tạm lỗ do tụt giá trong ngày',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.emerald,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // 2 cột số liệu: Đã mua hôm nay | Chốt bán vựa lớn
                            IntrinsicHeight(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Đã mua hôm nay',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.mutedInk,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          AppFormatters.formatKg(summary.totalPurchasedKg),
                                          style: AppTheme.numberStyle(size: 21),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Vốn: ${AppFormatters.formatMoney(summary.totalPurchaseCapital)}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.mutedInk,
                                            fontFeatures: AppTheme.tabularNums,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 1.2,
                                    margin: const EdgeInsets.symmetric(horizontal: 12),
                                    color: AppColors.dividerSoft,
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Chốt bán vựa lớn',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.mutedInk,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          summary.hasDepotSale
                                              ? AppFormatters.formatMoney(
                                                  summary.realizedProfit,
                                                  showPlus: true,
                                                )
                                              : 'Chưa chốt',
                                          style: AppTheme.numberStyle(
                                            size: 21,
                                            color: !summary.hasDepotSale
                                                ? AppColors.amberGold
                                                : (summary.realizedProfit >= 0
                                                    ? AppColors.emerald
                                                    : AppColors.terracotta),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          summary.hasDepotSale
                                              ? '${summary.depotSaleCount} chuyến • ${AppFormatters.formatKg(summary.depotSoldKg)}'
                                              : 'Vào Thống kê để chốt',
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.mutedInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Thanh công cụ riêng cho Nhân viên (Xem phiếu hôm nay + Nạp/Gửi ca offline dự phòng)
              if (!isOwner)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Container(
                      padding: const EdgeInsets.all(14),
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
                              const Icon(Icons.badge_rounded, color: AppColors.mossDark),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Ca trực: ${store.activeOperatorName} • ${todayReceipts.length} phiếu hôm nay',
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    _openTodayReceiptsForStaff(context, todayReceipts),
                                child: const Text(
                                  'Xem phiếu',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (!store.isCloudSignedIn) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _staffImportPriceHandover(context),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 44),
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                    ),
                                    icon: const Icon(Icons.download_rounded, size: 18),
                                    label: const Text(
                                      'Nạp giá từ Chủ',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => _staffExportShiftClosing(context),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.amberGold,
                                      minimumSize: const Size(0, 44),
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                    ),
                                    icon: const Icon(Icons.upload_rounded, size: 18),
                                    label: const Text(
                                      'Xuất chốt ca',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => store.exitOfflineRoleToSetup(),
                                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                                label: const Text('Đổi vai trò / Đổi tên ca trực'),
                              ),
                            ),
                          ],
                          if (store.isCloudSignedIn)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () async {
                                  await store.signOutCloud();
                                },
                                icon: const Icon(Icons.logout_rounded, size: 18),
                                label: const Text('Đăng xuất tài khoản'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

              // 3. Tiêu đề Bảng giá hiện hành
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18, isOwner ? 0 : 14, 18, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Bảng giá hiện hành',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.charcoalInk,
                        ),
                      ),
                      if (latestRound != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.mossSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Đợt ${latestRound.roundNumber} • ${AppFormatters.formatTime(latestRound.timestamp)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.mossDark,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 4. Danh sách thẻ giá từng loại mít
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                sliver: SliverList.separated(
                  itemCount: board.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _GradePriceCard(snapshot: board[index]);
                  },
                ),
              ),
            ],
          ),

          // 5. Nút nổi thao tác nhanh phía dưới
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: ElevatedButton.icon(
              onPressed: onQuickCreateReceipt,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.mossDark,
                minimumSize: const Size(double.infinity, 58),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                elevation: 6,
              ),
              icon: const Icon(Icons.scale_rounded, size: 24),
              label: const Text(
                '+ Cân mua & Xuất 2 phiếu',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GradePriceCard extends StatelessWidget {
  final GradePriceSnapshot snapshot;

  const _GradePriceCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final diff = snapshot.diffFromPrevious;
    late Color badgeBg;
    late Color badgeFg;
    late String badgeText;

    if (diff > 0) {
      badgeBg = AppColors.emeraldBg;
      badgeFg = AppColors.emerald;
      badgeText = '↑ ${AppFormatters.formatMoney(diff)}';
    } else if (diff < 0) {
      badgeBg = AppColors.terracottaBg;
      badgeFg = AppColors.terracotta;
      badgeText = '↓ ${AppFormatters.formatMoney(diff.abs())}';
    } else {
      badgeBg = AppColors.neutralBadgeBg;
      badgeFg = AppColors.neutralBadgeText;
      badgeText = 'Giữ nguyên';
    }

    final historyStrip = snapshot.intradayHistory
        .map((p) => '${p.label}: ${AppFormatters.formatShortPrice(p.price)}')
        .join('  →  ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.ivoryCard,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Color(snapshot.grade.colorValue),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  snapshot.grade.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.charcoalInk,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                snapshot.currentPrice > 0
                    ? AppFormatters.formatMoney(snapshot.currentPrice)
                    : 'Chưa nhập giá',
                style: AppTheme.numberStyle(
                  size: 26,
                  weight: FontWeight.w900,
                  color: AppColors.mossDark,
                ),
              ),
              if (snapshot.currentPrice > 0)
                const Text(
                  ' /kg',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedInk,
                  ),
                ),
            ],
          ),
          if (historyStrip.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.creamBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                historyStrip,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedInk,
                  fontFeatures: AppTheme.tabularNums,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
