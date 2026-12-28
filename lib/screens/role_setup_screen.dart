import 'package:flutter/material.dart';

import '../models/ledger_data.dart';
import '../state/ledger_store.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_hero_header.dart';
import '../widgets/firebase_auth_dialog.dart';

class RoleSetupScreen extends StatefulWidget {
  final LedgerStore store;

  const RoleSetupScreen({super.key, required this.store});

  @override
  State<RoleSetupScreen> createState() => _RoleSetupScreenState();
}

class _RoleSetupScreenState extends State<RoleSetupScreen> {
  final TextEditingController _staffNameCtrl = TextEditingController(text: 'Nhân viên 1');

  @override
  void dispose() {
    _staffNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _chooseStaffOffline() async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.ivoryCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Tên nhân viên trực ca',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: _staffNameCtrl,
          decoration: const InputDecoration(
            labelText: 'Tên in trên Liên 2 Nội bộ',
            hintText: 'VD: Anh Tuấn, Chị Hạnh...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy', style: TextStyle(fontSize: 16)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(_staffNameCtrl.text.trim()),
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 48)),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (name == null) return;
    await widget.store.selectOfflineRole(
      role: UserRole.staff,
      staffName: name.isEmpty ? 'Nhân viên' : name,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CurvedHeroHeader(
              bottomPadding: 42,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chào mừng đến Sổ Mít',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Chọn vai trò sử dụng cho điện thoại này. Mọi phiếu cân đều lưu an toàn ngay cả khi mất mạng.',
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFFE1ECE6),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Nút đăng nhập Firebase (tự nhận đúng vai trò Chủ hoặc Nhân viên)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.ivoryCard,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: AppColors.cardShadow,
                      border: Border.all(
                        color: AppColors.amberGold.withAlpha(115),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.amberBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.cloud_sync_rounded,
                                color: AppColors.amberGold,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Đăng nhập Đồng bộ Firebase',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.charcoalInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Khuyên dùng khi nhà bạn và nhân viên dùng 2 máy riêng. Mất 4G vẫn lập phiếu bình thường, có mạng tự đồng bộ giá & phiếu ngay lập tức.',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.mutedInk,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: () => showFirebaseAuthSheet(
                            context: context,
                            store: widget.store,
                          ),
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('Đăng nhập tài khoản Chủ / Nhân viên'),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),
                  const Text(
                    'Hoặc dùng ngay chế độ Offline trên máy:',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Thẻ chọn Máy Chủ Vựa
                  _RoleCard(
                    icon: Icons.storefront_rounded,
                    iconBg: AppColors.mossSoft,
                    iconColor: AppColors.mossDark,
                    title: 'Máy Chủ Vựa (Gia đình)',
                    description:
                        'Đầy đủ toàn bộ chức năng: cập nhật nhiều đợt giá, cân mua & xuất 2 liên, xem tạm lỗ tụt giá, chốt bán vựa lớn, thống kê tháng và quản lý loại mít.',
                    buttonText: 'Mở chế độ Chủ Vựa',
                    isPrimary: true,
                    onPressed: () => widget.store.selectOfflineRole(
                      role: UserRole.owner,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Thẻ chọn Máy Nhân Viên (Ghi hộ)
                  _RoleCard(
                    icon: Icons.badge_rounded,
                    iconBg: AppColors.creamTint,
                    iconColor: AppColors.charcoalInk,
                    title: 'Máy Nhân Viên (Ghi hộ)',
                    description:
                        'Chỉ hiển thị Bảng giá và Lập phiếu xuất 2 liên. Ẩn hoàn toàn doanh thu, vốn, giá chốt vựa lớn, thống kê lời/lỗ và không cho phép xóa phiếu.',
                    buttonText: 'Mở chế độ Nhân Viên',
                    isPrimary: false,
                    onPressed: _chooseStaffOffline,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String description;
  final String buttonText;
  final bool isPrimary;
  final VoidCallback onPressed;

  const _RoleCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.buttonText,
    required this.isPrimary,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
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
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.charcoalInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.mutedInk,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          if (isPrimary)
            ElevatedButton(onPressed: onPressed, child: Text(buttonText))
          else
            OutlinedButton(onPressed: onPressed, child: Text(buttonText)),
        ],
      ),
    );
  }
}
