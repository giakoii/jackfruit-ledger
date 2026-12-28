import '../utils/json_helpers.dart';

class PriceRound {
  final String id;
  final String dateKey; // yyyy-MM-dd
  final int roundNumber; // 1, 2, 3...
  final DateTime timestamp;
  final Map<String, int> pricesByGradeId; // gradeId -> VND/kg
  final String note;
  final String createdByName;

  const PriceRound({
    required this.id,
    required this.dateKey,
    required this.roundNumber,
    required this.timestamp,
    required this.pricesByGradeId,
    this.note = '',
    this.createdByName = 'Chủ vựa',
  });

  int priceOf(String gradeId) => pricesByGradeId[gradeId] ?? 0;

  PriceRound copyWith({
    String? id,
    String? dateKey,
    int? roundNumber,
    DateTime? timestamp,
    Map<String, int>? pricesByGradeId,
    String? note,
    String? createdByName,
  }) {
    return PriceRound(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      roundNumber: roundNumber ?? this.roundNumber,
      timestamp: timestamp ?? this.timestamp,
      pricesByGradeId: pricesByGradeId ?? this.pricesByGradeId,
      note: note ?? this.note,
      createdByName: createdByName ?? this.createdByName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dateKey': dateKey,
      'roundNumber': roundNumber,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'pricesByGradeId': pricesByGradeId,
      'note': note,
      'createdByName': createdByName,
    };
  }

  factory PriceRound.fromJson(Map<String, dynamic> json) {
    final rawMap = json['pricesByGradeId'];
    final parsedPrices = <String, int>{};
    if (rawMap is Map) {
      rawMap.forEach((key, value) {
        parsedPrices[key.toString()] = (value as num?)?.round() ?? 0;
      });
    }
    return PriceRound(
      id: (json['id'] ?? '').toString(),
      dateKey: (json['dateKey'] ?? '').toString(),
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      timestamp: JsonHelpers.parseTimestamp(json['timestamp']),
      pricesByGradeId: parsedPrices,
      note: (json['note'] ?? '').toString(),
      createdByName: (json['createdByName'] ?? 'Chủ vựa').toString(),
    );
  }
}
