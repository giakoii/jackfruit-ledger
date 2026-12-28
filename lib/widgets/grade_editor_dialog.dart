import 'package:flutter/material.dart';

import '../models/jackfruit_grade.dart';
import '../theme/app_theme.dart';

class GradeEditResult {
  final String name;
  final String shortCode;
  final int colorValue;

  const GradeEditResult({
    required this.name,
    required this.shortCode,
    required this.colorValue,
  });
}

Future<GradeEditResult?> showGradeEditorDialog({
  required BuildContext context,
  JackfruitGrade? existing,
}) {
  return showDialog<GradeEditResult>(
    context: context,
    builder: (ctx) => _GradeEditorDialogBody(existing: existing),
  );
}

class _GradeEditorDialogBody extends StatefulWidget {
  final JackfruitGrade? existing;

  const _GradeEditorDialogBody({this.existing});

  @override
  State<_GradeEditorDialogBody> createState() => _GradeEditorDialogBodyState();
}

class _GradeEditorDialogBodyState extends State<_GradeEditorDialogBody> {
  static const List<int> _palette = [
    0xFF244235,
    0xFF3E7A5B,
    0xFFC98A2C,
    0xFF8C6239,
    0xFFB83B2A,
    0xFF4F5D75,
    0xFF6B4E71,
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late int _selectedColor;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _codeCtrl = TextEditingController(text: widget.existing?.shortCode ?? '');
    _selectedColor = widget.existing?.colorValue ?? _palette.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final code = _codeCtrl.text.trim().isEmpty
        ? name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase()
        : _codeCtrl.text.trim().toUpperCase();
    Navigator.of(context).pop(
      GradeEditResult(
        name: name,
        shortCode: code,
        colorValue: _selectedColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.ivoryCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        widget.existing == null ? 'Thêm loại mít mới' : 'Sửa loại mít',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên loại mít',
                hintText: 'VD: Kem nhất, Kem nhì, Mít thái...',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _codeCtrl,
              maxLength: 4,
              decoration: const InputDecoration(
                labelText: 'Viết tắt ngắn (2-4 ký tự)',
                hintText: 'VD: KL, KN, RD',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Màu chấm nhận diện:',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: _palette.map((colorVal) {
                final isSelected = _selectedColor == colorVal;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = colorVal),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Color(colorVal),
                      shape: BoxShape.circle,
                      border: isSelected
                          ? Border.all(color: AppColors.charcoalInk, width: 3)
                          : null,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, color: Colors.white, size: 20)
                        : null,
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy', style: TextStyle(fontSize: 16)),
        ),
        ElevatedButton(
          onPressed: _save,
          style: ElevatedButton.styleFrom(minimumSize: const Size(110, 48)),
          child: const Text('Lưu lại'),
        ),
      ],
    );
  }
}
