class JackfruitGrade {
  final String id;
  final String name;
  final String shortCode;
  final int colorValue;
  final int sortOrder;

  const JackfruitGrade({
    required this.id,
    required this.name,
    required this.shortCode,
    required this.colorValue,
    required this.sortOrder,
  });

  JackfruitGrade copyWith({
    String? id,
    String? name,
    String? shortCode,
    int? colorValue,
    int? sortOrder,
  }) {
    return JackfruitGrade(
      id: id ?? this.id,
      name: name ?? this.name,
      shortCode: shortCode ?? this.shortCode,
      colorValue: colorValue ?? this.colorValue,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'shortCode': shortCode,
      'colorValue': colorValue,
      'sortOrder': sortOrder,
    };
  }

  factory JackfruitGrade.fromJson(Map<String, dynamic> json) {
    return JackfruitGrade(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      shortCode: (json['shortCode'] ?? '').toString(),
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF244235,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  static List<JackfruitGrade> defaultGrades() {
    return const [
      JackfruitGrade(
        id: 'grade_kem_lon',
        name: 'Kem lớn',
        shortCode: 'KL',
        colorValue: 0xFF244235,
        sortOrder: 0,
      ),
      JackfruitGrade(
        id: 'grade_kem_nho',
        name: 'Kem nhỏ',
        shortCode: 'KN',
        colorValue: 0xFF3E7A5B,
        sortOrder: 1,
      ),
      JackfruitGrade(
        id: 'grade_kem_ba',
        name: 'Kem ba',
        shortCode: 'K3',
        colorValue: 0xFFC98A2C,
        sortOrder: 2,
      ),
      JackfruitGrade(
        id: 'grade_mit_cho',
        name: 'Mít chợ',
        shortCode: 'MC',
        colorValue: 0xFF8C6239,
        sortOrder: 3,
      ),
      JackfruitGrade(
        id: 'grade_ruot_do',
        name: 'Mít ruột đỏ',
        shortCode: 'RD',
        colorValue: 0xFFB83B2A,
        sortOrder: 4,
      ),
    ];
  }
}
