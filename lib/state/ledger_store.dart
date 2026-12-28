import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../models/depot_sale.dart';
import '../models/jackfruit_grade.dart';
import '../models/ledger_data.dart';
import '../models/price_round.dart';
import '../models/purchase_receipt.dart';
import '../models/shift_packet.dart';
import '../services/firebase_sync_service.dart';
import '../services/ledger_calculator.dart';
import '../services/ledger_storage.dart';
import '../services/shift_transfer_service.dart';
import '../utils/formatters.dart';

class LedgerStore extends ChangeNotifier {
  final LedgerStorage _storage = LedgerStorage();
  final FirebaseSyncService _cloud = FirebaseSyncService();

  LedgerData _data = LedgerData.initial();
  DateTime _selectedDate = DateTime.now();
  bool _isReady = false;
  bool _hasNetwork = true;
  final Map<String, bool> _pendingByStream = {};
  final Set<String> _pendingMergeRoundIds = {};
  final Set<String> _pendingMergeReceiptIds = {};
  final Set<String> _pendingMergeSaleIds = {};
  CloudSyncState _syncState = CloudSyncState.localOffline;
  String _syncMessage = 'Đang lưu offline trên máy';
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  LedgerData get data => _data;
  DateTime get selectedDate => _selectedDate;
  String get selectedDateKey => AppFormatters.toDateKey(_selectedDate);
  bool get isReady => _isReady;
  bool get hasNetwork => _hasNetwork;
  CloudSyncState get syncState => _syncState;
  String get syncMessage => _syncMessage;
  bool get isFirebaseAvailable => _cloud.isAvailable;
  bool get isCloudSignedIn => _cloud.isSignedIn;
  CloudUserProfile? get cloudProfile => _cloud.currentProfile;

  UserRole get role => _cloud.currentProfile?.role ?? _data.deviceRole;
  bool get isOwner => role == UserRole.owner;
  bool get isStaff => role == UserRole.staff;

  bool get _hasPendingCloudWrites => _pendingByStream.values.any((v) => v);

  String get activeOperatorName {
    if (_cloud.currentProfile != null) {
      return _cloud.currentProfile!.displayName;
    }
    return isOwner ? 'Chủ vựa' : _data.staffDisplayName;
  }

  bool get canUpdatePrice => isOwner || _data.staffCanUpdatePrice;
  bool get canEditUnitPrice => isOwner || _data.staffCanEditUnitPrice;

  Future<void> init() async {
    _data = await _storage.load();
    if (_data.deviceRole == UserRole.staff) {
      final now = DateTime.now();
      _selectedDate = DateTime(now.year, now.month, now.day);
    }

    // Theo dõi trạng thái mạng Wi-Fi / 4G để hiển thị rõ trạng thái đồng bộ cho người dùng
    final initialConn = await Connectivity().checkConnectivity();
    _hasNetwork = _isConnected(initialConn);
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      _hasNetwork = _isConnected(results);
      _refreshSyncBadge();
    });

    final firebaseOk = await _cloud.tryInitialize();
    if (firebaseOk) {
      final restored = await _cloud.restoreExistingSession(cachedData: _data);
      if (restored != null) {
        if (restored.role == UserRole.staff) {
          final now = DateTime.now();
          _selectedDate = DateTime(now.year, now.month, now.day);
        }
        _data = _data.copyWith(
          hasSelectedRole: true,
          deviceRole: restored.role,
          staffDisplayName: restored.role == UserRole.staff
              ? restored.displayName
              : _data.staffDisplayName,
          cloudUid: restored.uid,
          cloudEmail: restored.email,
          cloudShopId: restored.shopId,
          depotSales: restored.role == UserRole.staff ? const [] : _data.depotSales,
        );
        await _storage.save(_data);
        await _attachCloudListeners();
      }
    }

    _refreshSyncBadge();
    _isReady = true;
    notifyListeners();
  }

  bool _isConnected(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  void _refreshSyncBadge() {
    if (!_cloud.isSignedIn) {
      _syncState = CloudSyncState.localOffline;
      _syncMessage = _cloud.isAvailable
          ? 'Offline trên máy (Chưa đăng nhập Cloud)'
          : 'Đang lưu offline trên máy';
    } else if (!_hasNetwork || _hasPendingCloudWrites) {
      _syncState = CloudSyncState.pendingOffline;
      _syncMessage = !_hasNetwork
          ? 'Mất mạng — Lưu tạm, tự đồng bộ khi có 4G/Wi-Fi'
          : 'Đang đồng bộ dữ liệu lên Firebase...';
    } else {
      _syncState = CloudSyncState.synced;
      _syncMessage = 'Đã đồng bộ Firebase';
    }
    notifyListeners();
  }

  void _runCloudWrite(Future<void> Function() action) {
    unawaited(
      action().catchError((Object e) {
        _syncState = CloudSyncState.error;
        _syncMessage = 'Lỗi đồng bộ: ${FirebaseSyncService.friendlyAuthError(e)}';
        notifyListeners();
      }),
    );
  }

  List<T> _mergeWithPendingLocal<T>({
    required List<T> remoteItems,
    required List<T> localItems,
    required Set<String> pendingIds,
    required String Function(T) idOf,
  }) {
    if (pendingIds.isEmpty) return remoteItems;
    final remoteIds = {for (final item in remoteItems) idOf(item)};
    pendingIds.removeWhere(remoteIds.contains);
    if (pendingIds.isEmpty) return remoteItems;

    final merged = [...remoteItems];
    for (final local in localItems) {
      final id = idOf(local);
      if (pendingIds.contains(id) && !remoteIds.contains(id)) {
        merged.add(local);
      }
    }
    return merged;
  }

  Future<void> _attachCloudListeners() async {
    _pendingByStream.clear();
    _syncState = CloudSyncState.syncing;
    _syncMessage = 'Đang kết nối Firebase...';
    notifyListeners();

    await _cloud.startListeners(
      CloudCallbacks(
        onConfigChanged: (profile, canUpdatePrice, canEditUnitPrice, sellers) {
          _data = _data.copyWith(
            shopProfile: profile,
            staffCanUpdatePrice: canUpdatePrice,
            staffCanEditUnitPrice: canEditUnitPrice,
            recentSellers: sellers.isNotEmpty ? sellers : _data.recentSellers,
          );
          _persistLocalOnly();
        },
        onGradesChanged: (grades) {
          _data = _data.copyWith(grades: grades);
          _persistLocalOnly();
        },
        onPriceRoundsChanged: (rounds) {
          final merged = _mergeWithPendingLocal<PriceRound>(
            remoteItems: rounds,
            localItems: _data.priceRounds,
            pendingIds: _pendingMergeRoundIds,
            idOf: (r) => r.id,
          )..sort((a, b) => a.timestamp.compareTo(b.timestamp));
          _data = _data.copyWith(priceRounds: merged);
          _persistLocalOnly();
        },
        onReceiptsChanged: (receipts) {
          final merged = _mergeWithPendingLocal<PurchaseReceipt>(
            remoteItems: receipts,
            localItems: _data.receipts,
            pendingIds: _pendingMergeReceiptIds,
            idOf: (r) => r.id,
          )..sort((a, b) => b.timestamp.compareTo(a.timestamp));
          _data = _data.copyWith(receipts: merged);
          _persistLocalOnly();
        },
        onDepotSalesChanged: (sales) {
          if (isOwner) {
            final merged = _mergeWithPendingLocal<DepotSale>(
              remoteItems: sales,
              localItems: _data.depotSales,
              pendingIds: _pendingMergeSaleIds,
              idOf: (s) => s.id,
            )..sort((a, b) => b.timestamp.compareTo(a.timestamp));
            _data = _data.copyWith(depotSales: merged);
            _persistLocalOnly();
          }
        },
        onMetadataChanged: (streamKey, hasPending, isFromCache) {
          _pendingByStream[streamKey] = hasPending;
          _refreshSyncBadge();
        },
        onError: (msg) {
          _syncState = CloudSyncState.error;
          _syncMessage = msg;
          notifyListeners();
        },
      ),
      staffDateKey: AppFormatters.toDateKey(DateTime.now()),
    );
  }

  Future<void> _persistLocalOnly() async {
    await _storage.save(_data);
    notifyListeners();
  }

  void setSelectedDate(DateTime date) {
    if (isStaff) return;
    _selectedDate = DateTime(date.year, date.month, date.day);
    notifyListeners();
  }

  // ===== CHỌN VAI TRÒ & ĐĂNG NHẬP FIREBASE =====

  Future<void> selectOfflineRole({
    required UserRole role,
    String staffName = 'Nhân viên',
  }) async {
    if (role == UserRole.staff) {
      final now = DateTime.now();
      _selectedDate = DateTime(now.year, now.month, now.day);
    }
    _data = _data.copyWith(
      hasSelectedRole: true,
      deviceRole: role,
      staffDisplayName: staffName.trim().isEmpty ? 'Nhân viên' : staffName.trim(),
      // Nếu chuyển sang máy nhân viên offline mới thì không giữ giá bán vựa lớn
      depotSales: role == UserRole.staff ? const [] : _data.depotSales,
    );
    await _storage.save(_data);
    _refreshSyncBadge();
  }

  /// Thoát chế độ Offline về màn hình chọn vai trò (dùng khi chọn nhầm vai trò hoặc đổi nhân viên trực ca).
  Future<void> exitOfflineRoleToSetup() async {
    if (_cloud.isSignedIn) return;
    _data = _data.copyWith(
      hasSelectedRole: false,
      depotSales: isStaff ? const [] : _data.depotSales,
    );
    await _storage.save(_data);
    _refreshSyncBadge();
  }

  Future<CloudUserProfile> signInCloud({
    required String email,
    required String password,
  }) async {
    final profile = await _cloud.signIn(email: email, password: password);
    final hadOfflineSession = _data.hasSelectedRole &&
        (_data.cloudShopId.isEmpty || _data.cloudShopId == profile.shopId);

    _pendingMergeRoundIds.clear();
    _pendingMergeReceiptIds.clear();
    _pendingMergeSaleIds.clear();

    if (profile.role == UserRole.owner) {
      final onlyUntouchedSeed = _data.receipts.isEmpty &&
          _data.depotSales.isEmpty &&
          _data.priceRounds.length == 1 &&
          _data.priceRounds.first.id.startsWith('round_init_');

      if (hadOfflineSession && !onlyUntouchedSeed) {
        _pendingMergeRoundIds.addAll(_data.priceRounds.map((r) => r.id));
        _pendingMergeReceiptIds.addAll(_data.receipts.map((r) => r.id));
        _pendingMergeSaleIds.addAll(_data.depotSales.map((s) => s.id));
      }

      _data = _data.copyWith(
        hasSelectedRole: true,
        deviceRole: UserRole.owner,
        cloudUid: profile.uid,
        cloudEmail: profile.email,
        cloudShopId: profile.shopId,
        priceRounds: hadOfflineSession ? _data.priceRounds : const [],
        receipts: hadOfflineSession ? _data.receipts : const [],
        depotSales: hadOfflineSession ? _data.depotSales : const [],
      );
      await _storage.save(_data);
      await _attachCloudListeners();

      if (hadOfflineSession && !onlyUntouchedSeed) {
        final snapshot = _data;
        _runCloudWrite(() => _cloud.pushAllLocalDataToCloud(snapshot));
      }
    } else {
      final now = DateTime.now();
      final todayKey = AppFormatters.toDateKey(now);
      _selectedDate = DateTime(now.year, now.month, now.day);

      List<PurchaseReceipt> stampedToday = const [];
      if (hadOfflineSession) {
        stampedToday = _data.receipts
            .where((r) => r.dateKey == todayKey)
            .map(
              (r) => r.createdByUid.isEmpty
                  ? r.copyWith(
                      createdByRole: UserRole.staff.wireValue,
                      createdByName: profile.displayName,
                      createdByUid: profile.uid,
                    )
                  : r,
            )
            .toList();
        _pendingMergeReceiptIds.addAll(stampedToday.map((r) => r.id));
      }

      _data = _data.copyWith(
        hasSelectedRole: true,
        deviceRole: UserRole.staff,
        staffDisplayName: profile.displayName,
        cloudUid: profile.uid,
        cloudEmail: profile.email,
        cloudShopId: profile.shopId,
        receipts: stampedToday,
        depotSales: const [],
      );
      await _storage.save(_data);
      await _attachCloudListeners();

      final toUpload = stampedToday
          .where((r) => !r.isCancelled && r.createdByUid == profile.uid)
          .toList();
      if (toUpload.isNotEmpty) {
        _runCloudWrite(() => _cloud.pushStaffOfflineReceipts(toUpload));
      }
    }

    _refreshSyncBadge();
    return profile;
  }

  Future<CloudUserProfile> registerOwnerCloud({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final profile = await _cloud.registerOwner(
      email: email,
      password: password,
      displayName: displayName,
      shopProfile: _data.shopProfile,
    );
    _data = _data.copyWith(
      hasSelectedRole: true,
      deviceRole: UserRole.owner,
      cloudUid: profile.uid,
      cloudEmail: profile.email,
      cloudShopId: profile.shopId,
    );
    await _storage.save(_data);
    await _cloud.pushAllLocalDataToCloud(_data);
    await _attachCloudListeners();
    _refreshSyncBadge();
    return profile;
  }

  Future<void> pushLocalToCloudNow() async {
    if (!isCloudSignedIn || !isOwner) return;
    _syncState = CloudSyncState.syncing;
    _syncMessage = 'Đang đẩy dữ liệu lên Firebase...';
    notifyListeners();
    await _cloud.pushAllLocalDataToCloud(_data);
    _refreshSyncBadge();
  }

  /// Đăng xuất Firebase, xóa thông tin phiên & dữ liệu mật vựa lớn rồi quay về màn chọn vai trò.
  Future<void> signOutCloud() async {
    await _cloud.signOut();
    _pendingByStream.clear();
    _pendingMergeRoundIds.clear();
    _pendingMergeReceiptIds.clear();
    _pendingMergeSaleIds.clear();

    _data = _data.copyWith(
      hasSelectedRole: false,
      deviceRole: UserRole.owner,
      cloudUid: '',
      cloudEmail: '',
      cloudShopId: '',
      depotSales: const [],
    );
    await _storage.save(_data);
    _refreshSyncBadge();
  }

  // ===== NGHIỆP VỤ ĐỢT GIÁ TRONG NGÀY =====

  List<GradePriceSnapshot> getSelectedDatePriceBoard() {
    return LedgerCalculator.buildPriceBoard(
      grades: _data.grades,
      allRounds: _data.priceRounds,
      dateKey: selectedDateKey,
    );
  }

  PriceRound? getLatestRoundForDate(String dateKey) {
    return LedgerCalculator.effectiveLatestRound(_data.priceRounds, dateKey);
  }

  Future<PriceRound> addPriceRound({
    required String dateKey,
    required Map<String, int> pricesByGradeId,
    String note = '',
  }) async {
    if (!canUpdatePrice) {
      throw StateError(
        'Tài khoản nhân viên hiện không được cấp quyền cập nhật đợt giá.',
      );
    }
    final dayRounds = LedgerCalculator.roundsForDate(_data.priceRounds, dateKey);
    final nextNum = dayRounds.isEmpty ? 1 : (dayRounds.last.roundNumber + 1);
    final now = DateTime.now();
    final targetDate = AppFormatters.parseDateKey(dateKey);
    final ts = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      now.hour,
      now.minute,
    );

    final newRound = PriceRound(
      id: AppFormatters.generateId('round'),
      dateKey: dateKey,
      roundNumber: nextNum,
      timestamp: ts,
      pricesByGradeId: Map<String, int>.from(pricesByGradeId),
      note: note.trim(),
      createdByName: activeOperatorName,
    );

    final updated = [..._data.priceRounds, newRound];
    _data = _data.copyWith(priceRounds: updated);
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.upsertPriceRound(newRound));
    }
    return newRound;
  }

  // ===== NGHIỆP VỤ PHIẾU CÂN MUA (2 LIÊN) =====

  String previewNextReceiptCode(String dateKey) {
    final targetDate = AppFormatters.parseDateKey(dateKey);
    final staffTag = isStaff
        ? AppFormatters.buildStaffCodeTag(
            activeOperatorName,
            uid: _cloud.currentProfile?.uid ?? '',
          )
        : null;
    final prefix = AppFormatters.receiptCodePrefix(
      targetDate,
      isStaff: isStaff,
      staffTag: staffTag,
    );

    int maxSeq = 0;
    final existingCodes = <String>{};
    for (final r in _data.receipts) {
      if (r.dateKey != dateKey) continue;
      existingCodes.add(r.code);
      final seq = AppFormatters.extractReceiptSequence(r.code, prefix);
      if (seq != null && seq > maxSeq) {
        maxSeq = seq;
      }
    }

    int nextSeq = maxSeq + 1;
    var candidate = AppFormatters.generateReceiptCode(
      targetDate,
      nextSeq,
      isStaff: isStaff,
      staffTag: staffTag,
    );
    while (existingCodes.contains(candidate)) {
      nextSeq++;
      candidate = AppFormatters.generateReceiptCode(
        targetDate,
        nextSeq,
        isStaff: isStaff,
        staffTag: staffTag,
      );
    }
    return candidate;
  }

  Future<PurchaseReceipt> createReceipt({
    required String dateKey,
    required String sellerName,
    required List<ReceiptLineItem> items,
    required bool isPaid,
    String note = '',
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Phiếu cân phải có ít nhất 1 loại mít.');
    }
    final latest = getLatestRoundForDate(dateKey);
    final code = previewNextReceiptCode(dateKey);
    final now = DateTime.now();
    final targetDate = AppFormatters.parseDateKey(dateKey);
    final ts = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      now.hour,
      now.minute,
      now.second,
    );

    final cleanSeller = sellerName.trim().isEmpty ? 'Khách lẻ' : sellerName.trim();
    final receipt = PurchaseReceipt(
      id: AppFormatters.generateId('rcpt'),
      code: code,
      dateKey: dateKey,
      timestamp: ts,
      sellerName: cleanSeller,
      items: List<ReceiptLineItem>.from(items),
      roundNumber: latest?.roundNumber ?? 1,
      roundTimeLabel:
          latest != null ? AppFormatters.formatTime(latest.timestamp) : '--:--',
      isPaid: isPaid,
      note: note.trim(),
      createdByRole: role.wireValue,
      createdByName: activeOperatorName,
      createdByUid: _cloud.currentProfile?.uid ?? '',
      isCancelled: false,
      cancelReason: '',
    );

    final sellers = [
      cleanSeller,
      ..._data.recentSellers
          .where((s) => s.toLowerCase() != cleanSeller.toLowerCase()),
    ].take(kMaxRecentSellers).toList();

    _data = _data.copyWith(
      receipts: [receipt, ..._data.receipts],
      recentSellers: sellers,
    );
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.upsertReceipt(receipt));
      if (isOwner) {
        _runCloudWrite(() => _cloud.saveConfig(
              shopProfile: _data.shopProfile,
              staffCanUpdatePrice: _data.staffCanUpdatePrice,
              staffCanEditUnitPrice: _data.staffCanEditUnitPrice,
              recentSellers: sellers,
            ));
      }
    }
    return receipt;
  }

  /// Đánh dấu hủy phiếu kèm lý do (cả Chủ và Nhân viên đều dùng được — chống xóa gian lận)
  Future<PurchaseReceipt?> cancelReceipt({
    required String receiptId,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Vui lòng nhập lý do hủy phiếu.');
    }
    final idx = _data.receipts.indexWhere((r) => r.id == receiptId);
    if (idx < 0) return null;
    if (_data.receipts[idx].isCancelled) return _data.receipts[idx];

    final updated = _data.receipts[idx].copyWith(
      isCancelled: true,
      cancelReason: cleanReason,
    );
    final list = [..._data.receipts];
    list[idx] = updated;
    _data = _data.copyWith(receipts: list);
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.cancelReceipt(
            receiptId: updated.id,
            cancelReason: cleanReason,
            fallbackReceipt: updated,
          ));
    }
    return updated;
  }

  /// Đổi trạng thái thanh toán (Chỉ Chủ vựa)
  Future<void> toggleReceiptPaid(String receiptId) async {
    if (!isOwner) return;
    final idx = _data.receipts.indexWhere((r) => r.id == receiptId);
    if (idx < 0) return;
    final updated = _data.receipts[idx].copyWith(isPaid: !_data.receipts[idx].isPaid);
    final list = [..._data.receipts];
    list[idx] = updated;
    _data = _data.copyWith(receipts: list);
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.upsertReceipt(updated));
    }
  }

  // ===== CHỐT CHUYẾN BÁN CHO VỰA LỚN (CHỈ CHỦ VỰA) =====

  Future<DepotSale?> addDepotSale({
    required String dateKey,
    required String depotName,
    required List<ReceiptLineItem> items,
    required int extraCost,
    String note = '',
  }) async {
    if (!isOwner) return null;
    final now = DateTime.now();
    final targetDate = AppFormatters.parseDateKey(dateKey);
    final sale = DepotSale(
      id: AppFormatters.generateId('sale'),
      dateKey: dateKey,
      timestamp: DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        now.hour,
        now.minute,
      ),
      depotName: depotName.trim().isEmpty ? 'Vựa lớn' : depotName.trim(),
      items: List<ReceiptLineItem>.from(items),
      extraCost: extraCost,
      note: note.trim(),
    );

    _data = _data.copyWith(depotSales: [sale, ..._data.depotSales]);
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.upsertDepotSale(sale));
    }
    return sale;
  }

  Future<void> deleteDepotSale(String saleId) async {
    if (!isOwner) return;
    _data = _data.copyWith(
      depotSales: _data.depotSales.where((s) => s.id != saleId).toList(),
    );
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.deleteDepotSale(saleId));
    }
  }

  // ===== TÙY BIẾN DANH MỤC LOẠI MÍT & CÀI ĐẶT (CHỈ CHỦ VỰA) =====

  Future<void> upsertGrade({
    String? existingId,
    required String name,
    required String shortCode,
    required int colorValue,
  }) async {
    if (!isOwner) return;
    final list = [..._data.grades];
    late JackfruitGrade saved;
    if (existingId != null) {
      final idx = list.indexWhere((g) => g.id == existingId);
      if (idx >= 0) {
        saved = list[idx].copyWith(
          name: name.trim(),
          shortCode: shortCode.trim().toUpperCase(),
          colorValue: colorValue,
        );
        list[idx] = saved;
      } else {
        saved = JackfruitGrade(
          id: existingId,
          name: name.trim(),
          shortCode: shortCode.trim().toUpperCase(),
          colorValue: colorValue,
          sortOrder: list.length,
        );
        list.add(saved);
      }
    } else {
      saved = JackfruitGrade(
        id: AppFormatters.generateId('grade'),
        name: name.trim(),
        shortCode: shortCode.trim().toUpperCase(),
        colorValue: colorValue,
        sortOrder: list.length,
      );
      list.add(saved);
    }

    _data = _data.copyWith(grades: list);
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.upsertGrade(saved));
    }
  }

  Future<void> deleteGrade(String gradeId) async {
    if (!isOwner) return;
    if (_data.grades.length <= 1) return;
    _data = _data.copyWith(
      grades: _data.grades.where((g) => g.id != gradeId).toList(),
    );
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.deleteGrade(gradeId));
    }
  }

  Future<void> updateShopProfile(ShopProfile profile) async {
    if (!isOwner) return;
    _data = _data.copyWith(shopProfile: profile);
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.saveConfig(
            shopProfile: profile,
            staffCanUpdatePrice: _data.staffCanUpdatePrice,
            staffCanEditUnitPrice: _data.staffCanEditUnitPrice,
            recentSellers: _data.recentSellers,
          ));
    }
  }

  Future<void> updateStaffPermissions({
    bool? canUpdatePrice,
    bool? canEditUnitPrice,
  }) async {
    if (!isOwner) return;
    _data = _data.copyWith(
      staffCanUpdatePrice: canUpdatePrice ?? _data.staffCanUpdatePrice,
      staffCanEditUnitPrice: canEditUnitPrice ?? _data.staffCanEditUnitPrice,
    );
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn) {
      _runCloudWrite(() => _cloud.saveConfig(
            shopProfile: _data.shopProfile,
            staffCanUpdatePrice: _data.staffCanUpdatePrice,
            staffCanEditUnitPrice: _data.staffCanEditUnitPrice,
            recentSellers: _data.recentSellers,
          ));
    }
  }

  // ===== KHÔI PHỤC JSON & GỘP CHỐT CA OFFLINE =====

  Future<void> restoreFromBackup(LedgerData imported) async {
    _data = imported.copyWith(
      hasSelectedRole: true,
      deviceRole: UserRole.owner,
      cloudUid: _data.cloudUid,
      cloudEmail: _data.cloudEmail,
      cloudShopId: _data.cloudShopId,
    );
    await _storage.save(_data);
    notifyListeners();
    if (_cloud.isSignedIn && isOwner) {
      await _cloud.pushAllLocalDataToCloud(_data);
    }
  }

  Future<void> applyPriceHandover(PriceHandoverPacket packet) async {
    final existingIds = {for (final r in _data.priceRounds) r.id};
    final mergedRounds = [..._data.priceRounds];
    for (final r in packet.todayPriceRounds) {
      if (!existingIds.contains(r.id)) {
        mergedRounds.add(r);
      }
    }
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _data = _data.copyWith(
      hasSelectedRole: true,
      deviceRole: UserRole.staff,
      staffDisplayName: packet.staffDisplayName,
      staffCanUpdatePrice: packet.staffCanUpdatePrice,
      staffCanEditUnitPrice: packet.staffCanEditUnitPrice,
      shopProfile: packet.shopProfile,
      grades: packet.grades.isNotEmpty ? packet.grades : _data.grades,
      priceRounds: mergedRounds,
      recentSellers: packet.recentSellers.isNotEmpty
          ? packet.recentSellers
          : _data.recentSellers,
      depotSales: const [],
    );
    await _storage.save(_data);
    notifyListeners();
  }

  Future<ShiftMergeResult> mergeShiftClosing(ShiftClosingPacket packet) async {
    final result = ShiftTransferService.mergeShiftClosingIntoLedger(
      currentData: _data,
      packet: packet,
    );
    _data = result.updatedData;
    await _storage.save(_data);
    notifyListeners();

    if (_cloud.isSignedIn && isOwner) {
      await _cloud.pushAllLocalDataToCloud(_data);
    }
    return result;
  }

  // ===== HÀM TÍNH THỐNG KÊ =====

  DailySummary getDailySummary(String dateKey) {
    return LedgerCalculator.calculateDailySummary(
      dateKey: dateKey,
      allRounds: _data.priceRounds,
      allReceipts: _data.receipts,
      allDepotSales: _data.depotSales,
    );
  }

  MonthlySummary getMonthlySummary(String monthKey) {
    return LedgerCalculator.calculateMonthlySummary(
      monthKey: monthKey,
      allRounds: _data.priceRounds,
      allReceipts: _data.receipts,
      allDepotSales: _data.depotSales,
    );
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _cloud.stopListeners();
    super.dispose();
  }
}
