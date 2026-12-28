import 'package:flutter/material.dart';

import '../models/ledger_data.dart';
import '../models/purchase_receipt.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Khung Hóa đơn 2 Liên chuẩn in ấn:
/// - 1 lần xuất gồm PHIẾU 1 (Liên Giao Khách) + đường cắt kéo + PHIẾU 2 (Liên Lưu Nội Bộ)
class DualReceiptSheet extends StatelessWidget {
  final PurchaseReceipt receipt;
  final ShopProfile shopProfile;
  final GlobalKey dualKey;
  final GlobalKey customerCopyKey;

  const DualReceiptSheet({
    super.key,
    required this.receipt,
    required this.shopProfile,
    required this.dualKey,
    required this.customerCopyKey,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: dualKey,
      child: Container(
        color: AppColors.creamBg,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepaintBoundary(
              key: customerCopyKey,
              child: _SingleReceiptCard(
                receipt: receipt,
                shopProfile: shopProfile,
                isInternalCopy: false,
              ),
            ),
            const SizedBox(height: 12),
            const _CutDividerLine(),
            const SizedBox(height: 12),
            _SingleReceiptCard(
              receipt: receipt,
              shopProfile: shopProfile,
              isInternalCopy: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _CutDividerLine extends StatelessWidget {
  const _CutDividerLine();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.content_cut_rounded, size: 18, color: AppColors.mutedInk),
        const SizedBox(width: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dashCount = (constraints.maxWidth / 10).floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  dashCount,
                  (_) => Container(
                    width: 6,
                    height: 1.5,
                    color: AppColors.mutedInk.withAlpha(153),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          'Cắt rời 2 liên',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.mutedInk,
          ),
        ),
      ],
    );
  }
}

class _SingleReceiptCard extends StatelessWidget {
  final PurchaseReceipt receipt;
  final ShopProfile shopProfile;
  final bool isInternalCopy;

  const _SingleReceiptCard({
    required this.receipt,
    required this.shopProfile,
    required this.isInternalCopy,
  });

  @override
  Widget build(BuildContext context) {
    final ribbonColor = isInternalCopy ? AppColors.amberGold : AppColors.mossDark;
    final ribbonLabel = isInternalCopy
        ? 'PHIẾU 2 • LIÊN LƯU NỘI BỘ'
        : 'PHIẾU 1 • LIÊN GIAO KHÁCH';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.ivoryCard,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppColors.cardShadow,
        border: Border.all(
          color: receipt.isCancelled
              ? AppColors.terracotta
              : AppColors.dividerSoft,
          width: receipt.isCancelled ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Dải băng nhận diện Liên 1 / Liên 2
          Container(
            color: receipt.isCancelled ? AppColors.terracotta : ribbonColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  ribbonLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  receipt.code,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (receipt.isCancelled) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: AppColors.terracottaBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'PHIẾU ĐÃ HỦY — Lý do: ${receipt.cancelReason}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
                ],

                // Thông tin đầu phiếu của vựa
                Text(
                  shopProfile.shopName.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.charcoalInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (shopProfile.phone.trim().isNotEmpty) 'SĐT: ${shopProfile.phone}',
                    if (shopProfile.address.trim().isNotEmpty) shopProfile.address,
                  ].join('  •  '),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppFormatters.formatDateTime(receipt.timestamp),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.mutedInk,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
                const SizedBox(height: 12),

                // Khách hàng
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.creamBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'Người bán: ',
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.mutedInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          receipt.sellerName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.charcoalInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Tiêu đề bảng chi tiết
                const Row(
                  children: [
                    Expanded(
                      flex: 32,
                      child: Text(
                        'Loại mít',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedInk,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 18,
                      child: Text(
                        'Số kg',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedInk,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 22,
                      child: Text(
                        'Đơn giá',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedInk,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 28,
                      child: Text(
                        'Thành tiền',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedInk,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 14, color: AppColors.dividerSoft),

                // Các dòng mít
                ...receipt.items.map((item) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 32,
                          child: Text(
                            item.gradeName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoalInk,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 18,
                          child: Text(
                            AppFormatters.formatKg(item.kg, withUnit: false),
                            textAlign: TextAlign.right,
                            style: AppTheme.numberStyle(size: 16, weight: FontWeight.w700),
                          ),
                        ),
                        Expanded(
                          flex: 22,
                          child: Text(
                            AppFormatters.formatMoney(item.unitPrice, withUnit: false),
                            textAlign: TextAlign.right,
                            style: AppTheme.numberStyle(
                              size: 15,
                              weight: FontWeight.w600,
                              color: AppColors.mutedInk,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 28,
                          child: Text(
                            AppFormatters.formatMoney(item.lineTotal, withUnit: false),
                            textAlign: TextAlign.right,
                            style: AppTheme.numberStyle(size: 16, weight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const Divider(height: 18, color: AppColors.dividerSoft),

                // Tổng cộng nổi bật
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.creamTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tổng khối lượng',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.mutedInk,
                            ),
                          ),
                          Text(
                            AppFormatters.formatKg(receipt.totalKg),
                            style: AppTheme.numberStyle(size: 18, weight: FontWeight.w800),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'TỔNG CỘNG',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.mossDark,
                            ),
                          ),
                          Text(
                            AppFormatters.formatMoney(receipt.totalAmount),
                            style: AppTheme.numberStyle(
                              size: 22,
                              weight: FontWeight.w900,
                              color: AppColors.mossDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Khung thông tin nội bộ riêng cho Liên 2
                if (isInternalCopy) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppColors.mossSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ghi chú nội bộ: Giá Đợt ${receipt.roundNumber} (${receipt.roundTimeLabel}) • ${receipt.isPaid ? 'Đã trả tiền mặt' : 'Ghi sổ / Chưa trả'}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.mossDark,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Người lập phiếu: ${receipt.createdByName}${receipt.note.isNotEmpty ? ' • ${receipt.note}' : ''}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.charcoalInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      receipt.isPaid ? '✓ Đã thanh toán' : '⏳ Ghi sổ công nợ',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: receipt.isPaid ? AppColors.emerald : AppColors.amberGold,
                      ),
                    ),
                    Column(
                      children: [
                        Text(
                          isInternalCopy ? 'Người thu mua ký' : 'Người bán ký nhận',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Container(
                          width: 110,
                          height: 1,
                          color: AppColors.dividerSoft,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
