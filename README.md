# Sổ Mít (`jackfruit-ledger`)

Ứng dụng **Flutter (Android & iOS)** hỗ trợ vựa thu mua mít quản lý giá thay đổi nhiều đợt trong ngày, tính song song **Tạm lỗ do tụt giá giữa ngày** và **Lãi/Lỗ thực khi chốt bán vựa lớn**, xuất **Hóa đơn 2 liên cùng lúc** (Liên 1 giao khách & Liên 2 lưu nội bộ). Ứng dụng hoạt động **Offline-first** và hỗ trợ đồng bộ tùy chọn qua **Firebase gói miễn phí (Spark)**.

---

## Tính năng chính

- **Bảng giá nhiều đợt (`PRC`):** Cập nhật giá thu mua nhiều lần trong ngày, theo dõi chênh lệch giữa các đợt và biểu đồ xu hướng giá.
- **Lập phiếu cân & Hóa đơn 2 liên (`RCP`):** Tạo phiếu cân nhanh theo loại mít, xem trước 2 liên song song, in/xuất **PDF A4**, lưu/chia sẻ ảnh **PNG** hoặc gửi riêng Liên 1 cho khách qua Zalo.
- **Thống kê, Tạm lỗ & Lãi thực (`ANL`):** Tính song song tạm lỗ do tụt giá trong ngày (bỏ qua phiếu đã hủy) và lãi/lỗ thực sau khi chốt chuyến bán vựa lớn có trừ chi phí phụ.
- **Danh mục loại mít & Sao lưu (`CAT`):** Quản lý danh sách loại mít, thông tin vựa, sao lưu và khôi phục dữ liệu JSON trên máy.
- **Chuyển ca Offline (`SHF`):** Đóng gói bảng giá / chốt ca và gộp lại không bị trùng lặp phiếu khi làm việc không có mạng.
- **Đồng bộ Firebase & Phân quyền (`SYN`):** Đăng nhập Email/Mật khẩu cho **Chủ vựa** và **Nhân viên**, đồng bộ Cloud Firestore có lưu đệm offline và khóa quyền chặt ở tầng Server qua `firestore.rules`.

---

## Công nghệ sử dụng

- **Framework & Ngôn ngữ:** Flutter, Dart (`>=3.3.0 <4.0.0`)
- **Lưu trữ cục bộ:** JSON atomic (`so_mit_data.json`) qua `path_provider`
- **Xuất phiếu & chia sẻ:** `pdf`, `printing`, `share_plus`, `file_picker`
- **Trạng thái mạng:** `connectivity_plus`
- **Cloud & Auth (tùy chọn):** `firebase_core`, `firebase_auth`, `cloud_firestore` (gói Spark)
- **Kiểm thử:** `flutter_test`, `flutter_lints`

---

## Cấu trúc thư mục & Phân chia chức năng

```text
jackfruit-ledger/
├── lib/
│   ├── main.dart                     # Điểm khởi chạy ứng dụng (COR)
│   ├── firebase_options.dart         # Cấu hình Firebase placeholder/thực (SYN)
│   ├── models/                       # Các mô hình dữ liệu
│   ├── screens/                      # Các màn hình chính
│   ├── services/                     # Nghiệp vụ tính toán, lưu trữ, xuất PDF, sync
│   ├── state/                        # Quản lý trạng thái (ledger_store.dart)
│   ├── theme/                        # Giao diện & bảng màu (app_theme.dart)
│   ├── utils/                        # Định dạng tiền tệ, khối lượng (formatters.dart)
│   └── widgets/                      # Các dialog và widget dùng chung
├── test/
│   └── ledger_calculator_test.dart   # Unit test tạm lỗ, lãi thực & gộp chốt ca (ANL)
├── android/                          # Cấu hình Gradle/manifest Android (CFG)
├── ios/                              # Cấu hình Runner/Info.plist iOS (CFG)
├── firestore.rules                   # Quy tắc phân quyền Firestore (SYN)
├── firestore.indexes.json            # Chỉ mục tổng hợp Firestore (SYN)
├── pubspec.yaml                      # Khai báo thư viện (CFG)
├── analysis_options.yaml             # Cấu hình linter (CFG)
├── README.md                         # Tài liệu tổng quan dự án (DOC)
└── README_CAI_DAT.md                 # Hướng dẫn cài đặt, build APK/iOS & Firebase (DOC)
```

| Mã | Chức năng |
| :--- | :--- |
| `PRC` | Bảng giá & các đợt giá trong ngày |
| `RCP` | Lập phiếu cân & xuất hóa đơn 2 liên |
| `ANL` | Thống kê, tạm lỗ/lãi thực & chốt vựa lớn |
| `CAT` | Danh mục loại mít, cài đặt & sao lưu JSON |
| `SHF` | Chuyển giao bảng giá & gộp chốt ca offline |
| `SYN` | Firebase Auth, Firestore Sync & phân quyền |
| `COR` | Khung ứng dụng, state, lưu trữ & UI dùng chung |
| `CFG` | Cấu hình build, nền tảng & rule dự án |
| `DOC` | Tài liệu dự án |

---

## Yêu cầu môi trường & Chạy nhanh

- **Flutter SDK:** 3.22 trở lên (Dart `>=3.3.0`)
- **Build Android:** Android SDK & JDK 17+
- **Build iOS:** macOS với Xcode 15+ và CocoaPods

Chạy thử chế độ Offline cục bộ (không cần Firebase):

```bash
flutter pub get
flutter test
flutter run
```

> Xem hướng dẫn chi tiết về **build APK (Android / Xiaomi)**, **cài đặt iOS**, và **cấu hình Firebase Spark** tại [README_CAI_DAT.md](README_CAI_DAT.md).

---

## Cấu hình Firebase (tùy chọn)

File [lib/firebase_options.dart](lib/firebase_options.dart) hiện sử dụng giá trị mẫu (`REPLACE_WITH_YOUR_FIREBASE_CONFIG`) nên ứng dụng chạy 100% offline ngay khi mở.

- Không commit `google-services.json`, `GoogleService-Info.plist`, `.env` hoặc bất kỳ API key / token thật nào vào repository công khai này (đã được chặn trong `.gitignore`).
- Để bật đồng bộ đám mây: chạy `flutterfire configure` và dán nội dung [firestore.rules](firestore.rules) vào tab Rules trên Firebase Console.

---

## Kiểm thử

```bash
flutter test
```

Bộ unit test hiện có trong [test/ledger_calculator_test.dart](test/ledger_calculator_test.dart) kiểm tra:
- Tính tạm lỗ khi giá tụt trong ngày và bỏ qua phiếu đã hủy.
- Tính lãi thực sau khi chốt bán cho vựa lớn và trừ chi phí phụ.
- Gộp file chốt ca 2 lần không bị nhân đôi phiếu.

---

## Quy ước Commit Git

Mọi commit tuân thủ quy tắc tại [.agents/rules/git-commit-convention.md](.agents/rules/git-commit-convention.md):

```text
[Fix|Add|Upd|Refactor][<SCOPE>] <Capitalized, concise, self-contained English title naming the changed file(s)>

- <Optional detail bullet in capitalized English>
```

- Không dùng mã nội bộ / handoff / review (như `(A1 + B5)`).
- Luôn ghi rõ tên file thay đổi và viết mô tả bằng tiếng Anh ngắn gọn, tự đứng độc lập.
