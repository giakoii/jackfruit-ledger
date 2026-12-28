import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/ledger_data.dart';

class LedgerStorage {
  static const String _fileName = 'so_mit_data.json';

  final Future<Directory> Function() _directoryProvider;
  Future<void> _writeQueue = Future<void>.value();
  int _writeCounter = 0;

  LedgerStorage({Future<Directory> Function()? directoryProvider})
      : _directoryProvider = directoryProvider ?? getApplicationDocumentsDirectory;

  Future<File> _getDataFile() async {
    final dir = await _directoryProvider();
    return File('${dir.path}/$_fileName');
  }

  Future<LedgerData> load() async {
    try {
      final file = await _getDataFile();
      if (!await file.exists()) {
        final initial = LedgerData.initial();
        await save(initial);
        return initial;
      }
      final raw = await file.readAsString(encoding: utf8);
      if (raw.trim().isEmpty) {
        return LedgerData.initial();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return LedgerData.fromJson(decoded);
      }
      if (decoded is Map) {
        return LedgerData.fromJson(Map<String, dynamic>.from(decoded));
      }
      return LedgerData.initial();
    } catch (_) {
      return LedgerData.initial();
    }
  }

  /// Ghi atomic tuần tự qua hàng đợi để tránh race condition khi nhiều stream Firestore cập nhật cùng lúc.
  Future<void> save(LedgerData data) {
    final encoded = const JsonEncoder.withIndent('  ').convert(data.toJson());
    final completer = Completer<void>();

    _writeQueue = _writeQueue.then((_) async {
      try {
        await _writeAtomic(encoded);
        completer.complete();
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });

    return completer.future;
  }

  Future<void> _writeAtomic(String encoded) async {
    final file = await _getDataFile();
    await file.parent.create(recursive: true);
    final tmpFile = File('${file.path}.${++_writeCounter}.tmp');
    await tmpFile.writeAsString(encoded, encoding: utf8, flush: true);
    try {
      await tmpFile.rename(file.path);
    } on FileSystemException {
      // Fallback cho nền tảng không cho ghi đè trực tiếp khi rename
      if (await file.exists()) {
        await file.delete();
      }
      await tmpFile.rename(file.path);
    }
  }
}
