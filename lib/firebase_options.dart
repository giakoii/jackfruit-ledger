import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

/// Tệp cấu hình Firebase cho Sổ Mít (gói Spark miễn phí).
///
/// Cách 1 (Nhanh nhất): Chạy lệnh `flutterfire configure` trong thư mục dự án
/// để tự động ghi đè tệp này bằng khóa thật của dự án Firebase nhà bạn.
///
/// Cách 2 (Thủ công): Chép `google-services.json` (Android) và
/// `GoogleService-Info.plist` (iOS) rồi điền khóa tương ứng bên dưới.
/// Khi chưa cấu hình, app tự chạy 100% offline mượt mà không bị crash.
class DefaultFirebaseOptions {
  static const String _placeholder = 'REPLACE_WITH_YOUR_FIREBASE_CONFIG';

  static bool get isConfigured {
    final opts = currentPlatformOrNull;
    if (opts == null) return false;
    return opts.apiKey != _placeholder &&
        opts.projectId != _placeholder &&
        opts.appId != _placeholder;
  }

  static FirebaseOptions? get currentPlatformOrNull {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return null;
    }
  }

  static FirebaseOptions get currentPlatform {
    final opts = currentPlatformOrNull;
    if (opts == null) {
      throw UnsupportedError('DefaultFirebaseOptions chưa hỗ trợ nền tảng này.');
    }
    return opts;
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: _placeholder,
    appId: _placeholder,
    messagingSenderId: _placeholder,
    projectId: _placeholder,
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: _placeholder,
    appId: _placeholder,
    messagingSenderId: _placeholder,
    projectId: _placeholder,
    iosBundleId: 'com.somit.app',
  );
}
