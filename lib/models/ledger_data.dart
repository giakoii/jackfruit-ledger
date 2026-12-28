import '../utils/formatters.dart';
import '../utils/json_helpers.dart';
import 'depot_sale.dart';
import 'jackfruit_grade.dart';
import 'price_round.dart';
import 'purchase_receipt.dart';

const List<String> kDefaultRecentSellers = [
  'Chú Ba',
  'Cô Tư',
  'Anh Hùng',
  'Chị Lan',
];

const int kMaxRecentSellers = 20;

enum UserRole { owner, staff }

extension UserRoleCodec on UserRole {
  String get wireValue => this == UserRole.staff ? 'staff' : 'owner';

  static UserRole fromWire(dynamic raw) {
    return raw == 'staff' ? UserRole.staff : UserRole.owner;
  }
}

enum CloudSyncState {
  localOffline, // Chưa cấu hình hoặc chưa đăng nhập Firebase -> dùng Offline cục bộ
  synced, // Đã đồng bộ xong lên Cloud Firestore
  pendingOffline, // Đang mất mạng hoặc còn phiếu đang chờ đẩy lên đám mây
  syncing, // Đang kết nối / đồng bộ
  error, // Lỗi kết nối hoặc sai quyền
}

class ShopProfile {
  final String shopName;
  final String phone;
  final String address;

  const ShopProfile({
    this.shopName = 'Vựa Thu Mua Mít Gia Đình',
    this.phone = '0909 123 456',
    this.address = 'Tiền Giang',
  });

  ShopProfile copyWith({
    String? shopName,
    String? phone,
    String? address,
  }) {
    return ShopProfile(
      shopName: shopName ?? this.shopName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'shopName': shopName,
      'phone': phone,
      'address': address,
    };
  }

  factory ShopProfile.fromJson(Map<String, dynamic> json) {
    return ShopProfile(
      shopName: (json['shopName'] ?? 'Vựa Thu Mua Mít Gia Đình').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
    );
  }
}

class LedgerData {
  final int schemaVersion;
  final bool hasSelectedRole;
  final UserRole deviceRole;
  final String staffDisplayName;
  final bool staffCanUpdatePrice;
  final bool staffCanEditUnitPrice;
  final String cloudUid;
  final String cloudEmail;
  final String cloudShopId;
  final ShopProfile shopProfile;
  final List<JackfruitGrade> grades;
  final List<PriceRound> priceRounds;
  final List<PurchaseReceipt> receipts;
  final List<DepotSale> depotSales;
  final List<String> recentSellers;

  const LedgerData({
    this.schemaVersion = 1,
    this.hasSelectedRole = false,
    this.deviceRole = UserRole.owner,
    this.staffDisplayName = 'Nhân viên',
    this.staffCanUpdatePrice = true,
    this.staffCanEditUnitPrice = false,
    this.cloudUid = '',
    this.cloudEmail = '',
    this.cloudShopId = '',
    this.shopProfile = const ShopProfile(),
    required this.grades,
    required this.priceRounds,
    required this.receipts,
    required this.depotSales,
    required this.recentSellers,
  });

  LedgerData copyWith({
    int? schemaVersion,
    bool? hasSelectedRole,
    UserRole? deviceRole,
    String? staffDisplayName,
    bool? staffCanUpdatePrice,
    bool? staffCanEditUnitPrice,
    String? cloudUid,
    String? cloudEmail,
    String? cloudShopId,
    ShopProfile? shopProfile,
    List<JackfruitGrade>? grades,
    List<PriceRound>? priceRounds,
    List<PurchaseReceipt>? receipts,
    List<DepotSale>? depotSales,
    List<String>? recentSellers,
  }) {
    return LedgerData(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      hasSelectedRole: hasSelectedRole ?? this.hasSelectedRole,
      deviceRole: deviceRole ?? this.deviceRole,
      staffDisplayName: staffDisplayName ?? this.staffDisplayName,
      staffCanUpdatePrice: staffCanUpdatePrice ?? this.staffCanUpdatePrice,
      staffCanEditUnitPrice: staffCanEditUnitPrice ?? this.staffCanEditUnitPrice,
      cloudUid: cloudUid ?? this.cloudUid,
      cloudEmail: cloudEmail ?? this.cloudEmail,
      cloudShopId: cloudShopId ?? this.cloudShopId,
      shopProfile: shopProfile ?? this.shopProfile,
      grades: grades ?? this.grades,
      priceRounds: priceRounds ?? this.priceRounds,
      receipts: receipts ?? this.receipts,
      depotSales: depotSales ?? this.depotSales,
      recentSellers: recentSellers ?? this.recentSellers,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'hasSelectedRole': hasSelectedRole,
      'deviceRole': deviceRole.wireValue,
      'staffDisplayName': staffDisplayName,
      'staffCanUpdatePrice': staffCanUpdatePrice,
      'staffCanEditUnitPrice': staffCanEditUnitPrice,
      'cloudUid': cloudUid,
      'cloudEmail': cloudEmail,
      'cloudShopId': cloudShopId,
      'shopProfile': shopProfile.toJson(),
      'grades': grades.map((e) => e.toJson()).toList(),
      'priceRounds': priceRounds.map((e) => e.toJson()).toList(),
      'receipts': receipts.map((e) => e.toJson()).toList(),
      'depotSales': depotSales.map((e) => e.toJson()).toList(),
      'recentSellers': recentSellers,
    };
  }

  factory LedgerData.fromJson(Map<String, dynamic> json) {
    final grades = JsonHelpers.parseModelList(
      json['grades'],
      JackfruitGrade.fromJson,
    );
    final rounds = JsonHelpers.parseModelList(
      json['priceRounds'],
      PriceRound.fromJson,
    );
    final receipts = JsonHelpers.parseModelList(
      json['receipts'],
      PurchaseReceipt.fromJson,
    );
    final sales = JsonHelpers.parseModelList(
      json['depotSales'],
      DepotSale.fromJson,
    );

    final sellersRaw = json['recentSellers'];
    final sellers = <String>[];
    if (sellersRaw is List) {
      for (final s in sellersRaw) {
        final str = s.toString().trim();
        if (str.isNotEmpty) sellers.add(str);
      }
    }

    final profileRaw = json['shopProfile'];
    final profile = profileRaw is Map
        ? ShopProfile.fromJson(Map<String, dynamic>.from(profileRaw))
        : const ShopProfile();

    return LedgerData(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      hasSelectedRole: json['hasSelectedRole'] == true,
      deviceRole: UserRoleCodec.fromWire(json['deviceRole']),
      staffDisplayName: (json['staffDisplayName'] ?? 'Nhân viên').toString(),
      staffCanUpdatePrice: json['staffCanUpdatePrice'] != false,
      staffCanEditUnitPrice: json['staffCanEditUnitPrice'] == true,
      cloudUid: (json['cloudUid'] ?? '').toString(),
      cloudEmail: (json['cloudEmail'] ?? '').toString(),
      cloudShopId: (json['cloudShopId'] ?? '').toString(),
      shopProfile: profile,
      grades: grades.isEmpty ? JackfruitGrade.defaultGrades() : grades,
      priceRounds: rounds,
      receipts: receipts,
      depotSales: sales,
      recentSellers: sellers,
    );
  }

  factory LedgerData.initial() {
    final now = DateTime.now();
    final todayKey = AppFormatters.toDateKey(now);
    final defaultGrades = JackfruitGrade.defaultGrades();

    return LedgerData(
      hasSelectedRole: false,
      deviceRole: UserRole.owner,
      staffDisplayName: 'Nhân viên',
      staffCanUpdatePrice: true,
      staffCanEditUnitPrice: false,
      shopProfile: const ShopProfile(),
      grades: defaultGrades,
      priceRounds: [
        PriceRound(
          id: 'round_init_$todayKey',
          dateKey: todayKey,
          roundNumber: 1,
          timestamp: DateTime(now.year, now.month, now.day, 7, 0),
          pricesByGradeId: const {
            'grade_kem_lon': 30000,
            'grade_kem_nho': 19000,
            'grade_kem_ba': 9000,
            'grade_mit_cho': 6000,
            'grade_ruot_do': 36000,
          },
          note: 'Giá mở sổ đầu ngày',
          createdByName: 'Chủ vựa',
        ),
      ],
      receipts: const [],
      depotSales: const [],
      recentSellers: kDefaultRecentSellers,
    );
  }
}
