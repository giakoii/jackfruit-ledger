import 'package:flutter/material.dart';

import '../models/purchase_receipt.dart';
import '../services/receipt_export_service.dart';
import '../state/ledger_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/curved_hero_header.dart';
import '../widgets/dual_receipt_sheet.dart';

class DualReceiptPreviewScreen extends StatefulWidget {
  final LedgerStore store;
  final String receiptId;

  const DualReceiptPreviewScreen({
    super.key,
    required this.store,
    required this.receiptId,
  });

  @override
  State<DualReceiptPreviewScreen> createState() =>
      _DualReceiptPreviewScreenState();
}

class _DualReceiptPreviewScreenState extends State<DualReceiptPreviewScreen> {
  final GlobalKey _dualKey = GlobalKey();
  final GlobalKey _customerKey = GlobalKey();
  bool _exporting = false;

  PurchaseReceipt? _findReceipt() {
    for (final r in widget.store.data.receipts) {
      if (r.id == widget.receiptId) return r;
    }
    return null;
  }

  Future<void> _runExport(Future<void> Function() action, String successMsg) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await action();
      if (!mounted) return;
      if (successMsg.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(successMsg, style: const TextStyle(fontSize: 15)),
            backgroundColor: AppColors.mossDark,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể xuất phiếu: $e'),
          backgroundColor: AppColors.terracotta,
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _promptCancelReceipt(PurchaseReceipt receipt) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _CancelReceiptDialog(),
    );
    if (reason == null || reason.isEmpty) return;

    await widget.store.cancelReceipt(receiptId: receipt.id, reason: reason);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã đánh dấu hủy phiếu và đồng bộ lý do vào sổ.'),
        backgroundColor: AppColors.terracotta,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final receipt = _findReceipt();
        if (receipt == null) {
          return Scaffold(
            backgroundColor: AppColors.creamBg,
            appBar: AppBar(title: const Text('Không tìm thấy phiếu')),
            body: const Center(
              child: Text(
                'Phiếu cân này không còn tồn tại.',
                style: TextStyle(fontSize: 17),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.creamBg,
          body: Column(
            children: [
              // 1. Compact Curved Deep Moss Green Header
              CurvedHeroHeader(
                bottomPadding: 18,
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        'Xuất Hóa Đơn (2 Liên)',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.amberGold,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        '1 lần xuất = 2 phiếu',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Scrollable 2-Copy Preview
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DualReceiptSheet(
                        receipt: receipt,
                        shopProfile: widget.store.data.shopProfile,
                        dualKey: _dualKey,
                        customerCopyKey: _customerKey,
                      ),
                      const SizedBox(height: 16),

                      // Nút đánh dấu hủy phiếu (chống xóa lén) & nút Đổi trạng thái trả tiền (Chủ)
                      if (!receipt.isCancelled)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: [
                              if (widget.store.isOwner) ...[
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        widget.store.toggleReceiptPaid(receipt.id),
                                    icon: Icon(
                                      receipt.isPaid
                                          ? Icons.edit_note_rounded
                                          : Icons.check_circle_outline_rounded,
                                    ),
                                    label: Text(
                                      receipt.isPaid
                                          ? 'Đổi sang Ghi sổ'
                                          : 'Đánh dấu Đã trả',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _promptCancelReceipt(receipt),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.terracotta,
                                    side: const BorderSide(
                                      color: AppColors.terracotta,
                                      width: 1.5,
                                    ),
                                  ),
                                  icon: const Icon(Icons.cancel_outlined),
                                  label: const Text('Đánh dấu hủy phiếu'),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 3. Fixed Bottom Export Dock
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: AppColors.dockShadow,
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _exporting
                            ? null
                            : () => _runExport(
                                  () => ReceiptExportService.printOrExportDualPdf(
                                    dualReceiptKey: _dualKey,
                                    receiptCode: receipt.code,
                                  ),
                                  '',
                                ),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 56),
                        ),
                        icon: _exporting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.print_rounded, size: 24),
                        label: const Text('Xuất / In Cả 2 Phiếu Cùng Lúc'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _exporting
                                  ? null
                                  : () => _runExport(
                                        () => ReceiptExportService.shareDualImage(
                                          dualReceiptKey: _dualKey,
                                          receiptCode: receipt.code,
                                          sellerName: receipt.sellerName,
                                        ),
                                        '',
                                      ),
                              icon: const Icon(Icons.image_outlined, size: 20),
                              label: const Text('Lưu ảnh 2 phiếu'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _exporting
                                  ? null
                                  : () => _runExport(
                                        () => ReceiptExportService
                                            .shareCustomerCopyOnly(
                                          customerCopyKey: _customerKey,
                                          receiptCode: receipt.code,
                                          sellerName: receipt.sellerName,
                                          formattedTotal: AppFormatters.formatMoney(
                                            receipt.totalAmount,
                                          ),
                                        ),
                                        '',
                                      ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.amberGold,
                                minimumSize: const Size(0, 52),
                              ),
                              icon: const Icon(Icons.send_rounded, size: 20),
                              label: const Text('Gửi Zalo Khách'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
  }
}

class _CancelReceiptDialog extends StatefulWidget {
  const _CancelReceiptDialog();

  @override
  State<_CancelReceiptDialog> createState() => _CancelReceiptDialogState();
}

class _CancelReceiptDialogState extends State<_CancelReceiptDialog> {
  final TextEditingController _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.ivoryCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text(
        'Đánh dấu hủy phiếu này?',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Phiếu sẽ KHÔNG bị xóa mất mà được gạch hủy kèm lý do để Chủ vựa đối chiếu. Số ký và tiền của phiếu hủy sẽ không cộng vào sổ.',
            style: TextStyle(fontSize: 15, color: AppColors.mutedInk),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reasonCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Bắt buộc nhập lý do hủy',
              hintText: 'VD: Cân nhầm số ký, lập lại phiếu mới...',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng', style: TextStyle(fontSize: 16)),
        ),
        ElevatedButton(
          onPressed: () {
            final text = _reasonCtrl.text.trim();
            if (text.isEmpty) return;
            Navigator.of(context).pop(text);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.terracotta,
            minimumSize: const Size(120, 48),
          ),
          child: const Text('Xác nhận hủy'),
        ),
      ],
    );
  }
}
