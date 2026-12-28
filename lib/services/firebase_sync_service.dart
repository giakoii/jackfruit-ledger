import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';
import '../models/depot_sale.dart';
import '../models/jackfruit_grade.dart';
import '../models/ledger_data.dart';
import '../models/price_round.dart';
import '../models/purchase_receipt.dart';
import '../utils/formatters.dart';

class CloudUserProfile {
  final String uid;
  final String email;
  final String shopId;
  final UserRole role;
  final String displayName;

  const CloudUserProfile({
    required this.uid,
    required this.email,
    required this.shopId,
    required this.role,
    required this.displayName,
  });
}

class CloudCallbacks {
  final void Function(
    ShopProfile profile,
    bool canUpdatePrice,
    bool canEditUnitPrice,
    List<String> recentSellers,
  ) onConfigChanged;
  final void Function(List<JackfruitGrade> grades) onGradesChanged;
  final void Function(List<PriceRound> rounds) onPriceRoundsChanged;
  final void Function(List<PurchaseReceipt> receipts) onReceiptsChanged;
  final void Function(List<DepotSale> sales) onDepotSalesChanged;
  final void Function(String streamKey, bool hasPendingWrites, bool isFromCache)
      onMetadataChanged;
  final void Function(String message) onError;

  const CloudCallbacks({
    required this.onConfigChanged,
    required this.onGradesChanged,
    required this.onPriceRoundsChanged,
    required this.onReceiptsChanged,
    required this.onDepotSalesChanged,
    required this.onMetadataChanged,
    required this.onError,
  });
}

/// Dịch vụ Firebase gói miễn phí (Spark): Auth Email/Mật khẩu + Cloud Firestore Offline Persistence.
/// Tự động lưu đệm khi mất mạng và tự động đồng bộ ngay khi có 4G / Wi-Fi.
class FirebaseSyncService {
  static const int _maxWritesPerBatch = 450;
  static const int _staffPriceRoundLookbackDays = 14;

  bool _isInitialized = false;
  CloudUserProfile? _currentProfile;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  bool get isAvailable => _isInitialized;
  bool get isSignedIn => _isInitialized && _currentProfile != null;
  CloudUserProfile? get currentProfile => _currentProfile;

  static String friendlyAuthError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'Địa chỉ email không hợp lệ.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Sai email hoặc mật khẩu. Vui lòng kiểm tra lại.';
        case 'email-already-in-use':
          return 'Email này đã được đăng ký trước đó.';
        case 'weak-password':
          return 'Mật khẩu quá yếu. Vui lòng nhập tối thiểu 6 ký tự.';
        case 'network-request-failed':
          return 'Không có kết nối mạng. Vui lòng bật 4G/Wi-Fi rồi thử lại.';
        case 'too-many-requests':
          return 'Bạn thử quá nhiều lần. Vui lòng đợi ít phút rồi thử lại.';
        case 'user-disabled':
          return 'Tài khoản này đã bị tạm khóa.';
        default:
          return error.message ?? 'Không thể xác thực Firebase (${error.code}).';
      }
    }
    return error
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceFirst('Bad state: ', '');
  }

  Future<bool> tryInitialize() async {
    if (_isInitialized) return true;
    try {
      if (Firebase.apps.isEmpty) {
        if (DefaultFirebaseOptions.isConfigured) {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        } else {
          // Thử khởi tạo từ google-services.json / GoogleService-Info.plist gốc nếu có
          await Firebase.initializeApp();
        }
      }
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      _isInitialized = true;
      return true;
    } catch (_) {
      // Chưa cấu hình Firebase -> chạy thuần Offline cục bộ an toàn
      _isInitialized = false;
      return false;
    }
  }

  /// Khôi phục phiên đăng nhập cũ ưu tiên cache cục bộ để mở app khi mất mạng không bị rơi về màn chọn vai trò.
  Future<CloudUserProfile?> restoreExistingSession({LedgerData? cachedData}) async {
    if (!_isInitialized) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    // 1. Thử đọc profile từ Firestore offline cache trước
    try {
      final cachedProfile = await _loadUserProfile(
        user,
        options: const GetOptions(source: Source.cache),
      );
      _currentProfile = cachedProfile;
      // Làm mới ngầm từ server khi có mạng
      unawaited(_refreshProfileSilently(user));
      return cachedProfile;
    } catch (_) {
      // Bỏ qua nếu cache chưa có doc users/{uid}
    }

    // 2. Fallback từ metadata đã lưu trong so_mit_data.json nếu khớp đúng UID
    if (cachedData != null &&
        cachedData.cloudUid == user.uid &&
        cachedData.cloudShopId.isNotEmpty) {
      _currentProfile = CloudUserProfile(
        uid: user.uid,
        email: user.email ?? cachedData.cloudEmail,
        shopId: cachedData.cloudShopId,
        role: cachedData.deviceRole,
        displayName: cachedData.deviceRole == UserRole.owner
            ? 'Chủ vựa'
            : cachedData.staffDisplayName,
      );
      unawaited(_refreshProfileSilently(user));
      return _currentProfile;
    }

    // 3. Thử lấy từ server với timeout ngắn để tránh treo splash screen khi mất sóng
    try {
      _currentProfile = await _loadUserProfile(user).timeout(
        const Duration(seconds: 6),
      );
      return _currentProfile;
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshProfileSilently(User user) async {
    try {
      final latest = await _loadUserProfile(
        user,
        options: const GetOptions(source: Source.server),
      );
      _currentProfile = latest;
    } catch (_) {
      // Đang mất mạng hoặc tạm lỗi -> giữ nguyên profile cache
    }
  }

  Future<CloudUserProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (!_isInitialized) {
      throw StateError(
        'Ứng dụng chưa kết nối cấu hình Firebase. Xem file README_CAI_DAT.md để chạy flutterfire configure.',
      );
    }
    final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('Đăng nhập thất bại, vui lòng thử lại.');
    }
    final profile = await _loadUserProfile(user);
    _currentProfile = profile;
    return profile;
  }

  /// Chủ vựa tự tạo tài khoản mới và tự khởi tạo mã shop riêng trên Cloud Firestore
  Future<CloudUserProfile> registerOwner({
    required String email,
    required String password,
    required String displayName,
    required ShopProfile shopProfile,
  }) async {
    if (!_isInitialized) {
      throw StateError(
        'Ứng dụng chưa kết nối cấu hình Firebase. Xem file README_CAI_DAT.md để gắn Firebase miễn phí.',
      );
    }
    final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('Không thể tạo tài khoản Chủ vựa.');
    }
    final shopId =
        'shop_${user.uid.substring(0, user.uid.length >= 10 ? 10 : user.uid.length)}';
    final cleanName =
        displayName.trim().isEmpty ? 'Chủ vựa' : displayName.trim();
    final db = FirebaseFirestore.instance;
    final batch = db.batch();
    batch.set(db.collection('users').doc(user.uid), {
      'email': email.trim(),
      'shopId': shopId,
      'role': UserRole.owner.wireValue,
      'displayName': cleanName,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      db.collection('shops').doc(shopId).collection('config').doc('main'),
      {
        'shopProfile': shopProfile.toJson(),
        'staffCanUpdatePrice': true,
        'staffCanEditUnitPrice': false,
        'recentSellers': kDefaultRecentSellers,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();

    final profile = CloudUserProfile(
      uid: user.uid,
      email: email.trim(),
      shopId: shopId,
      role: UserRole.owner,
      displayName: cleanName,
    );
    _currentProfile = profile;
    return profile;
  }

  Future<void> signOut() async {
    await stopListeners();
    _currentProfile = null;
    if (_isInitialized) {
      await FirebaseAuth.instance.signOut();
    }
  }

  Future<CloudUserProfile> _loadUserProfile(
    User user, {
    GetOptions? options,
  }) async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get(options);
    if (!doc.exists || doc.data() == null) {
      throw StateError(
        'Tài khoản này chưa được gán vai trò (users/${user.uid}) trên Firestore. Xem mục Tạo tài khoản nhân viên trong README_CAI_DAT.md.',
      );
    }
    final data = doc.data()!;
    final role = UserRoleCodec.fromWire(data['role'] ?? 'staff');
    return CloudUserProfile(
      uid: user.uid,
      email: user.email ?? '',
      shopId: (data['shopId'] ?? '').toString(),
      role: role,
      displayName: (data['displayName'] ??
              (role == UserRole.owner ? 'Chủ vựa' : 'Nhân viên'))
          .toString(),
    );
  }

  DocumentReference<Map<String, dynamic>> _shopRef(String shopId) {
    return FirebaseFirestore.instance.collection('shops').doc(shopId);
  }

  /// Đăng ký lắng nghe Realtime Firestore (có bao gồm trạng thái Offline Cache & Pending Writes)
  Future<void> startListeners(
    CloudCallbacks callbacks, {
    String? staffDateKey,
  }) async {
    await stopListeners();
    final profile = _currentProfile;
    if (!_isInitialized || profile == null || profile.shopId.isEmpty) return;

    final shop = _shopRef(profile.shopId);
    final isStaff = profile.role == UserRole.staff;
    final activeDate = (staffDateKey != null && staffDateKey.isNotEmpty)
        ? staffDateKey
        : AppFormatters.toDateKey(DateTime.now());
    final priceCutoffDate = AppFormatters.toDateKey(
      AppFormatters.parseDateKey(activeDate)
          .subtract(const Duration(days: _staffPriceRoundLookbackDays)),
    );

    // 1. Cấu hình vựa & quyền nhân viên
    _subscriptions.add(
      shop
          .collection('config')
          .doc('main')
          .snapshots(includeMetadataChanges: true)
          .listen(
        (snap) {
          callbacks.onMetadataChanged(
            'config',
            snap.metadata.hasPendingWrites,
            snap.metadata.isFromCache,
          );
          final data = snap.data();
          if (data == null) return;
          final shopProfileRaw = data['shopProfile'];
          final shopProfile = shopProfileRaw is Map
              ? ShopProfile.fromJson(Map<String, dynamic>.from(shopProfileRaw))
              : const ShopProfile();
          final canUpdate = data['staffCanUpdatePrice'] != false;
          final canEditPrice = data['staffCanEditUnitPrice'] == true;
          final sellers = (data['recentSellers'] as List? ?? [])
              .map((e) => e.toString())
              .where((e) => e.trim().isNotEmpty)
              .toList();
          callbacks.onConfigChanged(shopProfile, canUpdate, canEditPrice, sellers);
        },
        onError: (e) => callbacks.onError('Lỗi đọc cấu hình: $e'),
      ),
    );

    // 2. Danh mục loại mít
    _subscriptions.add(
      shop.collection('grades').snapshots(includeMetadataChanges: true).listen(
        (snap) {
          callbacks.onMetadataChanged(
            'grades',
            snap.metadata.hasPendingWrites,
            snap.metadata.isFromCache,
          );
          final grades = snap.docs
              .map((d) => JackfruitGrade.fromJson({...d.data(), 'id': d.id}))
              .toList()
            ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          if (grades.isNotEmpty) {
            callbacks.onGradesChanged(grades);
          }
        },
        onError: (e) => callbacks.onError('Lỗi đọc danh mục mít: $e'),
      ),
    );

    // 3. Các đợt giá (Nhân viên chỉ lấy 14 ngày gần nhất để đủ kế thừa giá mà vẫn tiết kiệm quota)
    final Query<Map<String, dynamic>> priceRoundsQuery = isStaff
        ? shop
            .collection('price_rounds')
            .where('dateKey', isGreaterThanOrEqualTo: priceCutoffDate)
        : shop.collection('price_rounds');

    _subscriptions.add(
      priceRoundsQuery.snapshots(includeMetadataChanges: true).listen(
        (snap) {
          callbacks.onMetadataChanged(
            'price_rounds',
            snap.metadata.hasPendingWrites,
            snap.metadata.isFromCache,
          );
          final rounds = snap.docs
              .map((d) => PriceRound.fromJson({...d.data(), 'id': d.id}))
              .toList();
          callbacks.onPriceRoundsChanged(rounds);
        },
        onError: (e) => callbacks.onError('Lỗi đọc bảng giá: $e'),
      ),
    );

    // 4. Phiếu cân mua (Nhân viên CHỈ lắng nghe phiếu của ngày hiện tại)
    final Query<Map<String, dynamic>> receiptsQuery = isStaff
        ? shop.collection('receipts').where('dateKey', isEqualTo: activeDate)
        : shop.collection('receipts');

    _subscriptions.add(
      receiptsQuery.snapshots(includeMetadataChanges: true).listen(
        (snap) {
          callbacks.onMetadataChanged(
            'receipts',
            snap.metadata.hasPendingWrites,
            snap.metadata.isFromCache,
          );
          final receipts = snap.docs
              .map((d) => PurchaseReceipt.fromJson({...d.data(), 'id': d.id}))
              .toList()
            ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
          callbacks.onReceiptsChanged(receipts);
        },
        onError: (e) => callbacks.onError('Lỗi đọc phiếu cân: $e'),
      ),
    );

    // 5. Chốt chuyến bán cho vựa lớn — CHỈ LẮNG NGHE KHI LÀ CHỦ VỰA
    if (!isStaff) {
      _subscriptions.add(
        shop
            .collection('depot_sales')
            .snapshots(includeMetadataChanges: true)
            .listen(
          (snap) {
            callbacks.onMetadataChanged(
              'depot_sales',
              snap.metadata.hasPendingWrites,
              snap.metadata.isFromCache,
            );
            final sales = snap.docs
                .map((d) => DepotSale.fromJson({...d.data(), 'id': d.id}))
                .toList()
              ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
            callbacks.onDepotSalesChanged(sales);
          },
          onError: (e) => callbacks.onError('Lỗi đọc chuyến vựa lớn: $e'),
        ),
      );
    }
  }

  Future<void> stopListeners() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
  }

  // ===== CÁC HÀM ĐẨY DỮ LIỆU (Tự lưu vào hàng đợi offline của Firestore nếu mất mạng) =====

  Future<void> saveConfig({
    required ShopProfile shopProfile,
    required bool staffCanUpdatePrice,
    required bool staffCanEditUnitPrice,
    required List<String> recentSellers,
  }) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null || profile.role != UserRole.owner) return;
    await _shopRef(profile.shopId).collection('config').doc('main').set({
      'shopProfile': shopProfile.toJson(),
      'staffCanUpdatePrice': staffCanUpdatePrice,
      'staffCanEditUnitPrice': staffCanEditUnitPrice,
      'recentSellers': recentSellers,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> upsertGrade(JackfruitGrade grade) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null || profile.role != UserRole.owner) return;
    await _shopRef(profile.shopId)
        .collection('grades')
        .doc(grade.id)
        .set(grade.toJson(), SetOptions(merge: true));
  }

  Future<void> deleteGrade(String gradeId) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null || profile.role != UserRole.owner) return;
    await _shopRef(profile.shopId).collection('grades').doc(gradeId).delete();
  }

  Future<void> upsertPriceRound(PriceRound round) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null) return;
    await _shopRef(profile.shopId)
        .collection('price_rounds')
        .doc(round.id)
        .set(round.toJson(), SetOptions(merge: true));
  }

  Future<void> upsertReceipt(PurchaseReceipt receipt) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null) return;
    await _shopRef(profile.shopId)
        .collection('receipts')
        .doc(receipt.id)
        .set(receipt.toJson(), SetOptions(merge: true));
  }

  /// Hủy mềm phiếu bằng cập nhật từng phần (.update) để tránh diff nhầm trường cũ trên Firestore.
  Future<void> cancelReceipt({
    required String receiptId,
    required String cancelReason,
    PurchaseReceipt? fallbackReceipt,
  }) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null) return;
    final docRef = _shopRef(profile.shopId).collection('receipts').doc(receiptId);
    try {
      await docRef.update({
        'isCancelled': true,
        'cancelReason': cancelReason,
      });
    } on FirebaseException catch (e) {
      if (e.code == 'not-found' &&
          profile.role == UserRole.owner &&
          fallbackReceipt != null) {
        await docRef.set(fallbackReceipt.toJson(), SetOptions(merge: true));
      } else {
        rethrow;
      }
    }
  }

  Future<void> upsertDepotSale(DepotSale sale) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null || profile.role != UserRole.owner) return;
    await _shopRef(profile.shopId)
        .collection('depot_sales')
        .doc(sale.id)
        .set(sale.toJson(), SetOptions(merge: true));
  }

  Future<void> deleteDepotSale(String saleId) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null || profile.role != UserRole.owner) return;
    await _shopRef(profile.shopId).collection('depot_sales').doc(saleId).delete();
  }

  Future<void> _commitChunked(List<void Function(WriteBatch batch)> operations) async {
    for (int i = 0; i < operations.length; i += _maxWritesPerBatch) {
      final end = (i + _maxWritesPerBatch < operations.length)
          ? i + _maxWritesPerBatch
          : operations.length;
      final batch = FirebaseFirestore.instance.batch();
      for (int j = i; j < end; j++) {
        operations[j](batch);
      }
      await batch.commit();
    }
  }

  /// Đồng bộ toàn bộ dữ liệu offline hiện có trên máy Chủ lên Firestore (tự chia lô <= 450 writes/batch).
  Future<void> pushAllLocalDataToCloud(LedgerData data) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null || profile.role != UserRole.owner) return;
    final shop = _shopRef(profile.shopId);
    final ops = <void Function(WriteBatch)>[
      (batch) => batch.set(
            shop.collection('config').doc('main'),
            {
              'shopProfile': data.shopProfile.toJson(),
              'staffCanUpdatePrice': data.staffCanUpdatePrice,
              'staffCanEditUnitPrice': data.staffCanEditUnitPrice,
              'recentSellers': data.recentSellers,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          ),
      for (final g in data.grades)
        (batch) => batch.set(
              shop.collection('grades').doc(g.id),
              g.toJson(),
              SetOptions(merge: true),
            ),
      for (final r in data.priceRounds)
        (batch) => batch.set(
              shop.collection('price_rounds').doc(r.id),
              r.toJson(),
              SetOptions(merge: true),
            ),
      for (final rec in data.receipts)
        (batch) => batch.set(
              shop.collection('receipts').doc(rec.id),
              rec.toJson(),
              SetOptions(merge: true),
            ),
      for (final sale in data.depotSales)
        (batch) => batch.set(
              shop.collection('depot_sales').doc(sale.id),
              sale.toJson(),
              SetOptions(merge: true),
            ),
    ];
    await _commitChunked(ops);
  }

  /// Đẩy bổ sung các phiếu cân offline hợp lệ của nhân viên khi mới đăng nhập Cloud.
  Future<void> pushStaffOfflineReceipts(List<PurchaseReceipt> receipts) async {
    final profile = _currentProfile;
    if (!isSignedIn || profile == null || receipts.isEmpty) return;
    final shop = _shopRef(profile.shopId);
    final ops = <void Function(WriteBatch)>[
      for (final rec in receipts)
        if (!rec.isCancelled && rec.items.isNotEmpty && rec.totalKg > 0)
          (batch) => batch.set(
                shop.collection('receipts').doc(rec.id),
                rec.toJson(),
                SetOptions(merge: true),
              ),
    ];
    if (ops.isEmpty) return;
    await _commitChunked(ops);
  }
}
