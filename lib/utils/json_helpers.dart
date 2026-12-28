import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';

/// Shared helpers for safe JSON deserialization and file picking.
class JsonHelpers {
  static DateTime parseTimestamp(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    if (raw != null) {
      try {
        final dynamic dt = raw.toDate();
        if (dt is DateTime) return dt;
      } catch (_) {}
      try {
        final dynamic ms = raw.millisecondsSinceEpoch;
        if (ms is int) return DateTime.fromMillisecondsSinceEpoch(ms);
      } catch (_) {}
    }
    return DateTime.now();
  }

  static List<T> parseModelList<T>(
    dynamic raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw is! List) return <T>[];
    final result = <T>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        result.add(fromJson(item));
      } else if (item is Map) {
        result.add(fromJson(Map<String, dynamic>.from(item)));
      }
    }
    return result;
  }

  static Future<Map<String, dynamic>?> pickAndDecodeJsonMap({
    String invalidMessage = 'File JSON không hợp lệ.',
  }) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final file = result.files.single;
    String raw;
    if (file.path != null) {
      raw = await File(file.path!).readAsString(encoding: utf8);
    } else if (file.bytes != null) {
      raw = utf8.decode(file.bytes!);
    } else {
      return null;
    }

    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw FormatException(invalidMessage);
    }
    return Map<String, dynamic>.from(decoded);
  }
}
