import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/jackfruit_grade.dart';
import '../models/ledger_data.dart';
import '../services/backup_service.dart';
import '../services/shift_transfer_service.dart';
import '../state/ledger_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/curved_hero_header.dart';
import '../widgets/firebase_auth_dialog.dart';
import '../widgets/grade_editor_dialog.dart';
import '../widgets/sync_status_badge.dart';

class SettingsCatalogScreen extends StatelessWidget {
  final LedgerStore store;

  const SettingsCatalogScreen({super.key, required this.store});

  Future<void> _addOrEditGrade(BuildContext context, [JackfruitGrade? existing]) async {
    final res = await showGradeEditorDialog(context: context, existing: existing);
    if (res == null) return;
    await store.upsertGrade(
      existingId: existing?.id,
      name: res.name,
      shortCode: res.shortCode,
      colorValue: res.colorValue,
    );
  }

  Future<void> _confirmDeleteGrade(BuildContext context, JackfruitGrade grade) async {
    if (store.data.grades.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cần giữ lại ít nhất 1 loại mít trong danh mục.')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.ivoryCard,
        title: Text('Xóa loại "${grade.name}"?'),
        content: const Text(
          'Các phiếu cũ đã lập trước đây vẫn giữ nguyên tên và số liệu, không bị mất lịch sử.',
          style: TextStyle(fontSize: 15),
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
      await store.deleteGrade(grade.id);
    }
  }

  Future<void> _editShopProfile(BuildContext context) async {
    final updated = await showDialog<ShopProfile>(
      context: context,
      builder: (_) => _ShopProfileDialog(initial: store.data.shopProfile),
    );
    if (updated != null) {
      await store.updateShopProfile(updated);
    }
  }

  Future<void> _exportBackup(BuildContext context) async {
    try {
      await BackupService.exportFullBackupJson(store.data);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi sao lưu: $e'),
          backgroundColor: AppColors.terracotta,
        ),
      );
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    try {
      final imported = await BackupService.pickAndParseBackupJson();
      if (imported == null || !context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.ivoryCard,
          title: const Text('Xác nhận khôi phục dữ liệu'),
          content: Text(
            'File sao lưu gồm:\n'
            '• ${imported.grades.length} loại mít\n'
            '• ${imported.priceRounds.length} đợt giá\n'
            '• ${imported.receipts.length} phiếu cân\n'
            '• ${imported.depotSales.length} chuyến chốt vựa lớn\n\n'
            'Ghi đè vào dữ liệu hiện tại?',
            style: const TextStyle(fontSize: 15.5, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(minimumSize: const Size(110, 46)),
              child: const Text('Khôi phục'),
            ),
          ],
        ),
      );
      if (ok == true) {
        await store.restoreFromBackup(imported);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã khôi phục toàn bộ dữ liệu thành công.'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không đọc được file sao lưu: $e'),
          backgroundColor: AppColors.terracotta,
        ),
      );
    }
  }

  Future<void> _sendHandoverOffline(BuildContext context) async {
    final staffName = await showDialog<String>(
      context: context,
      builder: (_) => const _StaffHandoverNameDialog(),
    );
    if (staffName == null) return;
    await ShiftTransferService.exportPriceHandover(
      data: store.data,
      dateKey: store.selectedDateKey,
      staffName: staffName,
    );
  }

  Future<void> _mergeShiftClosingOffline(BuildContext context) async {
    try {
      final packet = await ShiftTransferService.pickShiftClosing();
      if (packet == null) return;
      final res = await store.mergeShiftClosing(packet);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã gộp chốt ca (${res.staffDisplayName}): +${res.addedReceipts} phiếu mới, ${res.updatedReceipts} cập nhật hủy, bỏ qua ${res.skippedDuplicates} trùng.',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi gộp file chốt ca: $e'),
          backgroundColor: AppColors.terracotta,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final grades = store.data.grades;
    final latestRound = store.getLatestRoundForDate(store.selectedDateKey);
    final profile = store.data.shopProfile;
    final cloudProfile = store.cloudProfile;

    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Curved Hero Header
            CurvedHeroHeader(
              bottomPadding: 54,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Loại Mít & Cài Đặt',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tùy chỉnh danh mục, đầu phiếu 2 liên, đồng bộ Firebase & sao lưu',
                    style: TextStyle(
                      fontSize: 15,
                      color: Color(0xFFE0ECE5),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Overlapping Card — Customizable Jackfruit Catalog
            Transform.translate(
              offset: const Offset(0, -34),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.ivoryCard,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Danh mục loại mít (${grades.length})',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => _addOrEditGrade(context),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: const Text('Thêm mới'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...grades.map((g) {
                        final price = latestRound?.priceOf(g.id) ?? 0;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.creamBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: Color(g.colorValue),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      g.name,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'Mã: ${g.shortCode} • ${price > 0 ? AppFormatters.formatMoney(price) : 'Chưa đặt giá'}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.mutedInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () => _addOrEditGrade(context, g),
                                child: const Text(
                                  'Sửa',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _confirmDeleteGrade(context, g),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.terracotta,
                                ),
                                child: const Text(
                                  'Xóa',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),

            // 3. Card — Firebase Cloud Sync & Phân quyền Nhân viên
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Đồng bộ Firebase & Nhân viên',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SyncStatusBadge(
                        state: store.syncState,
                        message: store.syncMessage,
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (cloudProfile != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.mossSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tài khoản Chủ: ${cloudProfile.email}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.mossDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Mã Vựa (shopId): ${cloudProfile.shopId}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: cloudProfile.shopId),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Đã sao chép Mã Vựa (shopId).'),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.copy_rounded, size: 17),
                                  label: const Text('Chép'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                await store.pushLocalToCloudNow();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Đã đồng bộ lên Firebase.'),
                                    backgroundColor: AppColors.emerald,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.sync_rounded, size: 20),
                              label: const Text('Đồng bộ ngay'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => store.signOutCloud(),
                              icon: const Icon(Icons.logout_rounded, size: 20),
                              label: const Text('Đăng xuất'),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      ElevatedButton.icon(
                        onPressed: () => showFirebaseAuthSheet(
                          context: context,
                          store: store,
                        ),
                        icon: const Icon(Icons.cloud_upload_rounded),
                        label: const Text('Đăng nhập / Bật đồng bộ Firebase Free'),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => store.exitOfflineRoleToSetup(),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          label: const Text('Đổi vai trò máy (Chủ / Nhân viên)'),
                        ),
                      ),
                    ],

                    const Divider(height: 26, color: AppColors.dividerSoft),
                    const Text(
                      'Quyền hạn của máy Nhân viên trực ca:',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.mossDark,
                      title: const Text(
                        'Cho phép nhân viên nhập đợt giá mới',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Bật nếu muốn nhân viên tự đổi giá khi bạn gọi điện báo giữa ngày (vẫn ẩn lỗ/lãi).',
                        style: TextStyle(fontSize: 13.5),
                      ),
                      value: store.data.staffCanUpdatePrice,
                      onChanged: (val) =>
                          store.updateStaffPermissions(canUpdatePrice: val),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.mossDark,
                      title: const Text(
                        'Cho phép nhân viên sửa tay đơn giá từng phiếu',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Nên TẮT để khóa cứng theo đúng đợt giá hiện hành, tránh sửa sai lệch.',
                        style: TextStyle(fontSize: 13.5),
                      ),
                      value: store.data.staffCanEditUnitPrice,
                      onChanged: (val) =>
                          store.updateStaffPermissions(canEditUnitPrice: val),
                    ),

                    const SizedBox(height: 8),
                    const Text(
                      'Dự phòng gửi/gộp ca qua Zalo (khi chưa dùng Firebase):',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _sendHandoverOffline(context),
                            child: const Text(
                              'Gửi bảng giá NV',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _mergeShiftClosingOffline(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.amberGold,
                              side: const BorderSide(
                                color: AppColors.amberGold,
                                width: 1.5,
                              ),
                            ),
                            child: const Text(
                              'Gộp file chốt ca',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 4. Card — Thông tin in trên hóa đơn 2 liên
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Thông tin in trên hóa đơn 2 liên',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 10),
                    _InfoRow(label: 'Tên cơ sở', value: profile.shopName),
                    _InfoRow(label: 'Số điện thoại', value: profile.phone),
                    _InfoRow(label: 'Địa chỉ', value: profile.address),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _editShopProfile(context),
                      icon: const Icon(Icons.edit_rounded),
                      label: const Text('Chỉnh sửa thông tin phiếu'),
                    ),
                  ],
                ),
              ),
            ),

            // 5. Card — Sao lưu & Khôi phục JSON độc lập (Google Drive / iCloud)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.ivoryCard,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Sao lưu & Khôi phục dữ liệu (JSON)',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Lưu dự phòng độc lập lên Google Drive / iCloud bất cứ lúc nào.',
                      style: TextStyle(fontSize: 14.5, color: AppColors.mutedInk),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _exportBackup(context),
                            icon: const Icon(Icons.backup_rounded, size: 20),
                            label: const Text('Sao lưu JSON'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _importBackup(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.amberGold,
                              side: const BorderSide(
                                color: AppColors.amberGold,
                                width: 1.5,
                              ),
                            ),
                            icon: const Icon(Icons.restore_rounded, size: 20),
                            label: const Text('Khôi phục'),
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
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.mutedInk,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '(Chưa nhập)' : value,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.charcoalInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShopProfileDialog extends StatefulWidget {
  final ShopProfile initial;

  const _ShopProfileDialog({required this.initial});

  @override
  State<_ShopProfileDialog> createState() => _ShopProfileDialogState();
}

class _ShopProfileDialogState extends State<_ShopProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial.shopName);
    _phoneCtrl = TextEditingController(text: widget.initial.phone);
    _addrCtrl = TextEditingController(text: widget.initial.address);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.ivoryCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text(
        'Thông tin in trên Hóa đơn 2 liên',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên cơ sở / Vựa mít'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Số điện thoại'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addrCtrl,
              decoration: const InputDecoration(labelText: 'Địa chỉ'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(context).pop(
              ShopProfile(
                shopName: _nameCtrl.text.trim().isEmpty
                    ? 'Vựa Thu Mua Mít Gia Đình'
                    : _nameCtrl.text.trim(),
                phone: _phoneCtrl.text.trim(),
                address: _addrCtrl.text.trim(),
              ),
            );
          },
          style: ElevatedButton.styleFrom(minimumSize: const Size(110, 46)),
          child: const Text('Lưu lại'),
        ),
      ],
    );
  }
}

class _StaffHandoverNameDialog extends StatefulWidget {
  const _StaffHandoverNameDialog();

  @override
  State<_StaffHandoverNameDialog> createState() =>
      _StaffHandoverNameDialogState();
}

class _StaffHandoverNameDialogState extends State<_StaffHandoverNameDialog> {
  final TextEditingController _nameCtrl =
      TextEditingController(text: 'Nhân viên 1');

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.ivoryCard,
      title: const Text('Gửi bảng giá cho Nhân viên (Zalo)'),
      content: TextField(
        controller: _nameCtrl,
        decoration: const InputDecoration(
          labelText: 'Tên nhân viên trực ca hôm nay',
          hintText: 'VD: Anh Tuấn',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_nameCtrl.text.trim()),
          style: ElevatedButton.styleFrom(minimumSize: const Size(110, 46)),
          child: const Text('Xuất & Gửi'),
        ),
      ],
    );
  }
}
