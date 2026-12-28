import 'dart:math';

class AppFormatters {
  static final Random _random = Random();

  static String generateId(String prefix) {
    final now = DateTime.now().microsecondsSinceEpoch;
    final rand = _random.nextInt(999999).toString().padLeft(6, '0');
    return '${prefix}_${now}_$rand';
  }

  /// Trả về khóa ngày chuẩn yyyy-MM-dd
  static String toDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Trả về khóa tháng chuẩn yyyy-MM
  static String toMonthKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return DateTime.now();
    return DateTime(
      int.tryParse(parts[0]) ?? DateTime.now().year,
      int.tryParse(parts[1]) ?? DateTime.now().month,
      int.tryParse(parts[2]) ?? DateTime.now().day,
    );
  }

  static String formatDayMonth(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m';
  }

  static String formatFullDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  static String formatDateLabel(DateTime dt) {
    final todayKey = toDateKey(DateTime.now());
    final key = toDateKey(dt);
    if (key == todayKey) {
      return 'Hôm nay, ${formatDayMonth(dt)}';
    }
    final yesterdayKey = toDateKey(DateTime.now().subtract(const Duration(days: 1)));
    if (key == yesterdayKey) {
      return 'Hôm qua, ${formatDayMonth(dt)}';
    }
    return formatFullDate(dt);
  }

  static String formatMonthLabel(String monthKey) {
    final parts = monthKey.split('-');
    if (parts.length != 2) return monthKey;
    final m = int.tryParse(parts[1]) ?? 1;
    return 'Tháng $m/${parts[0]}';
  }

  static String formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$h:$min';
  }

  static String formatDateTime(DateTime dt) {
    return '${formatFullDate(dt)} • ${formatTime(dt)}';
  }

  /// Định dạng tiền tệ kiểu Việt Nam: 28.000 đ hoặc -1.450.000 đ
  static String formatMoney(num value, {bool withUnit = true, bool showPlus = false}) {
    final rounded = value.round();
    final isNegative = rounded < 0;
    final absStr = rounded.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < absStr.length; i++) {
      final reverseIdx = absStr.length - i;
      buffer.write(absStr[i]);
      if (reverseIdx > 1 && reverseIdx % 3 == 1) {
        buffer.write('.');
      }
    }
    final sign = isNegative ? '-' : (showPlus && rounded > 0 ? '+' : '');
    return withUnit ? '$sign${buffer.toString()} đ' : '$sign${buffer.toString()}';
  }

  /// Định dạng rút gọn giá theo nghìn đồng: 28.000 -> 28k, 28.500 -> 28,5k
  static String formatShortPrice(num value) {
    if (value == 0) return '0đ';
    final k = value / 1000.0;
    if (k == k.roundToDouble()) {
      return '${k.round()}k';
    }
    final oneDec = (k * 10).round() / 10.0;
    return '${oneDec.toString().replaceAll('.', ',')}k';
  }

  /// Định dạng khối lượng kg: 1240 -> 1.240 kg, 12.5 -> 12,5 kg, -0.5 -> -0,5 kg
  static String formatKg(double kg, {bool withUnit = true}) {
    final rounded = (kg * 10).round() / 10.0;
    final isNeg = rounded < 0;
    final absRounded = rounded.abs();
    final intPart = absRounded.truncate();
    final decPart = ((absRounded - intPart) * 10).round();
    final intFormatted = formatMoney(intPart, withUnit: false);
    final sign = isNeg ? '-' : '';
    final result = decPart == 0 ? '$sign$intFormatted' : '$sign$intFormatted,$decPart';
    return withUnit ? '$result kg' : result;
  }

  /// Định dạng số kg để điền sẵn vào ô nhập liệu (không có dấu chấm phân cách nghìn).
  static String formatEditableKg(double kg) {
    if (kg <= 0) return '';
    final rounded = (kg * 10).round() / 10.0;
    if (rounded == rounded.roundToDouble()) {
      return rounded.round().toString();
    }
    return rounded.toString().replaceAll('.', ',');
  }

  /// Parse chuỗi số tiền hoặc số tổng quát (hỗ trợ phân cách nghìn kiểu Việt Nam: 28.000 -> 28000)
  static double parseNumber(String raw) {
    final cleaned = raw.trim().replaceAll(' ', '');
    if (cleaned.isEmpty) return 0;
    // Nếu có cả dấu chấm và dấu phẩy -> chấm là phân cách nghìn, phẩy là thập phân
    if (cleaned.contains('.') && cleaned.contains(',')) {
      final normalized = cleaned.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized) ?? 0;
    }
    if (cleaned.contains(',')) {
      return double.tryParse(cleaned.replaceAll(',', '.')) ?? 0;
    }
    // Nếu chỉ có nhiều dấu chấm hoặc 3 chữ số sau dấu chấm (vd: 28.000) -> phân cách nghìn
    final dotParts = cleaned.split('.');
    if (dotParts.length > 2 || (dotParts.length == 2 && dotParts[1].length == 3)) {
      return double.tryParse(cleaned.replaceAll('.', '')) ?? 0;
    }
    return double.tryParse(cleaned) ?? 0;
  }

  /// Parse riêng cho số kg: 1 dấu '.' hoặc ',' duy nhất luôn là dấu thập phân (12.500 -> 12.5, 12,5 -> 12.5)
  static double parseWeightKg(String raw) {
    final cleaned = raw.trim().replaceAll(' ', '');
    if (cleaned.isEmpty) return 0;
    final hasDot = cleaned.contains('.');
    final hasComma = cleaned.contains(',');
    if (hasDot && hasComma) {
      final lastDot = cleaned.lastIndexOf('.');
      final lastComma = cleaned.lastIndexOf(',');
      if (lastComma > lastDot) {
        return double.tryParse(cleaned.replaceAll('.', '').replaceAll(',', '.')) ?? 0;
      }
      return double.tryParse(cleaned.replaceAll(',', '')) ?? 0;
    }
    final dotCount = '.'.allMatches(cleaned).length;
    final commaCount = ','.allMatches(cleaned).length;
    if (dotCount > 1) {
      return double.tryParse(cleaned.replaceAll('.', '')) ?? 0;
    }
    if (commaCount > 1) {
      return double.tryParse(cleaned.replaceAll(',', '')) ?? 0;
    }
    if (commaCount == 1) {
      return double.tryParse(cleaned.replaceAll(',', '.')) ?? 0;
    }
    return double.tryParse(cleaned) ?? 0;
  }

  static String _stripVietnameseDiacritics(String input) {
    const map = {
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final buf = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      buf.write(map[ch] ?? ch);
    }
    return buf.toString();
  }

  /// Tạo mã viết tắt ngắn cho từng nhân viên để phân biệt mã phiếu giữa 2+ máy.
  static String buildStaffCodeTag(String operatorName, {String uid = ''}) {
    final ascii = _stripVietnameseDiacritics(operatorName).toUpperCase();
    final words = ascii
        .split(RegExp(r'[^A-Z0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();

    String tag;
    if (words.isEmpty) {
      tag = 'NV';
    } else if (words.length == 1) {
      final w = words.first;
      tag = w.length >= 2 ? w.substring(0, 2) : w;
    } else {
      final buf = StringBuffer();
      for (final w in words) {
        if (RegExp(r'^\d+$').hasMatch(w)) {
          buf.write(w);
        } else {
          buf.write(w[0]);
        }
      }
      final built = buf.toString();
      tag = built.length > 4 ? built.substring(0, 4) : built;
    }

    if (tag.isEmpty || tag == 'NV') {
      final uidClean = uid.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
      if (uidClean.isNotEmpty) {
        final suffix = uidClean.length >= 2 ? uidClean.substring(0, 2) : uidClean;
        return 'NV$suffix';
      }
      return 'NV';
    }
    return tag;
  }

  /// Tiền tố mã phiếu cân trong ngày (vd: #SM-2812-, #SM-2812-NV1-, #SM-2812-NV-AT-).
  static String receiptCodePrefix(
    DateTime date, {
    required bool isStaff,
    String? staffTag,
  }) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    if (!isStaff) {
      return '#SM-$d$m-';
    }
    final tag = (staffTag ?? '').trim().toUpperCase();
    if (tag.isEmpty || tag == 'NV') {
      return '#SM-$d$m-NV-';
    }
    if (tag.startsWith('NV')) {
      return '#SM-$d$m-$tag-';
    }
    return '#SM-$d$m-NV-$tag-';
  }

  /// Trích số thứ tự từ mã phiếu nếu khớp đúng tiền tố (bỏ qua mã nhân viên khi tìm mã chủ).
  static int? extractReceiptSequence(String code, String prefix) {
    if (!code.startsWith(prefix)) return null;
    final tail = code.substring(prefix.length);
    if (!RegExp(r'^\d+$').hasMatch(tail)) return null;
    return int.tryParse(tail);
  }

  /// Sinh mã phiếu cân: #SM-0912-01, #SM-0912-NV1-01 hoặc #SM-0912-NV-AT-01
  static String generateReceiptCode(
    DateTime date,
    int sequence, {
    required bool isStaff,
    String? staffTag,
  }) {
    final prefix = receiptCodePrefix(date, isStaff: isStaff, staffTag: staffTag);
    final seq = sequence.toString().padLeft(2, '0');
    return '$prefix$seq';
  }
}
