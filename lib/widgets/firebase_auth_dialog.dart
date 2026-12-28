import 'package:flutter/material.dart';

import '../services/firebase_sync_service.dart';
import '../state/ledger_store.dart';
import '../theme/app_theme.dart';

Future<bool> showFirebaseAuthSheet({
  required BuildContext context,
  required LedgerStore store,
  bool defaultRegisterOwner = false,
}) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _FirebaseAuthSheetBody(
      store: store,
      defaultRegisterOwner: defaultRegisterOwner,
    ),
  );
  return res == true;
}

class _FirebaseAuthSheetBody extends StatefulWidget {
  final LedgerStore store;
  final bool defaultRegisterOwner;

  const _FirebaseAuthSheetBody({
    required this.store,
    required this.defaultRegisterOwner,
  });

  @override
  State<_FirebaseAuthSheetBody> createState() => _FirebaseAuthSheetBodyState();
}

class _FirebaseAuthSheetBodyState extends State<_FirebaseAuthSheetBody> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController(text: 'Chủ vựa');
  late bool _isRegisterOwner;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _isRegisterOwner = widget.defaultRegisterOwner;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passwordCtrl.text;
    if (email.isEmpty || pass.length < 6) {
      setState(() {
        _error = 'Vui lòng nhập email hợp lệ và mật khẩu từ 6 ký tự trở lên.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (_isRegisterOwner) {
        await widget.store.registerOwnerCloud(
          email: email,
          password: pass,
          displayName: _nameCtrl.text.trim(),
        );
      } else {
        await widget.store.signInCloud(email: email, password: pass);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = FirebaseSyncService.friendlyAuthError(e);
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final firebaseReady = widget.store.isFirebaseAvailable;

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
              _isRegisterOwner
                  ? 'Tạo tài khoản Chủ Vựa (Firebase)'
                  : 'Đăng nhập Đồng bộ Firebase',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              _isRegisterOwner
                  ? 'Tạo tài khoản Chủ vựa để đẩy dữ liệu lên Firebase Free và cấp quyền cho máy nhân viên.'
                  : 'Đăng nhập bằng tài khoản Chủ vựa hoặc Nhân viên đã cấp — mất mạng vẫn ghi được, có mạng tự đồng bộ.',
              style: const TextStyle(fontSize: 15, color: AppColors.mutedInk),
            ),
            const SizedBox(height: 14),

            if (!firebaseReady)
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.amberBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Ứng dụng chưa được gắn tệp cấu hình dự án Firebase của nhà bạn.\n\n'
                  'Bạn vẫn dùng được 100% offline ngay bây giờ. Để bật đồng bộ đám mây miễn phí, hãy làm theo 4 bước trong file README_CAI_DAT.md (chạy flutterfire configure và dán firestore.rules).',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoalInk,
                  ),
                ),
              ),

            // Chuyển chế độ Đăng nhập / Đăng ký Chủ vựa
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    selected: !_isRegisterOwner,
                    label: const Center(child: Text('Đăng nhập (Chủ / NV)')),
                    onSelected: (_) => setState(() {
                      _isRegisterOwner = false;
                      _error = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    selected: _isRegisterOwner,
                    label: const Center(child: Text('Tạo mới Chủ vựa')),
                    onSelected: (_) => setState(() {
                      _isRegisterOwner = true;
                      _error = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (_isRegisterOwner) ...[
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tên hiển thị Chủ vựa',
                  hintText: 'VD: Ba / Mẹ / Anh Khôi',
                ),
              ),
              const SizedBox(height: 12),
            ],

            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email tài khoản',
                hintText: 'VD: chuvua@somit.vn hoặc nhanvien1@somit.vn',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mật khẩu (tối thiểu 6 ký tự)',
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.terracottaBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.terracotta,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loading ? null : _submit,
              icon: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_done_rounded),
              label: Text(
                _isRegisterOwner ? 'Tạo tài khoản & Bật đồng bộ' : 'Đăng nhập ngay',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
