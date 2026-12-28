import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/ledger_data.dart';
import '../utils/formatters.dart';
import '../utils/json_helpers.dart';

class BackupService {
  static Future<String> exportFullBackupJson(LedgerData data) async {
    final dir = await getTemporaryDirectory();
    final stamp = AppFormatters.toDateKey(DateTime.now()).replaceAll('-', '');
    final fileName = 'SoMit_SaoLuu_$stamp.json';
    final file = File('${dir.path}/$fileName');

    final payload = {
      'backupType': 'SOMIT_FULL_BACKUP_V1',
      'exportedAt': DateTime.now().toIso8601String(),
      'data': data.toJson(),
    };

    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      encoding: utf8,
      flush: true,
    );

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Sao lưu dữ liệu Sổ Mít ($stamp)',
      text: 'File sao lưu toàn bộ dữ liệu Sổ Mít (có thể lưu lên Google Drive hoặc iCloud).',
    );
    return fileName;
  }

  static Future<LedgerData?> pickAndParseBackupJson() async {
    final map = await JsonHelpers.pickAndDecodeJsonMap(
      invalidMessage: 'File JSON không đúng định dạng Sổ Mít.',
    );
    if (map == null) return null;
    if (map['backupType'] == 'SOMIT_FULL_BACKUP_V1' && map['data'] is Map) {
      return LedgerData.fromJson(Map<String, dynamic>.from(map['data']));
    }
    if (map.containsKey('grades') && map.containsKey('receipts')) {
      return LedgerData.fromJson(map);
    }
    throw const FormatException('Không nhận diện được cấu trúc dữ liệu Sổ Mít trong file này.');
  }
}
