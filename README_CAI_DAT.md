# Sổ Mít — Hướng Dẫn Cài Đặt, Build Android/iOS & Cấu Hình Firebase Free

Ứng dụng **Sổ Mít** (Flutter — Android & iOS) giúp quản lý giá mít biến động nhiều đợt trong ngày, tính song song **Tạm lỗ do tụt giá giữa ngày** và **Lãi/Lỗ thực chốt bán vựa lớn**, xuất **Hóa đơn 2 liên cùng lúc** (Liên 1 Giao khách + Liên 2 Lưu nội bộ), hoạt động **Offline-first** và tự động đồng bộ lên **Firebase gói miễn phí (Spark)** ngay khi có 4G/Wi-Fi.

---

## 1. Yêu cầu môi trường máy tính

* **Flutter SDK:** 3.22 trở lên (Dart >= 3.3.0)
* **Build Android (.apk):** Android Studio (Android SDK 35, JDK 17)
* **Build iOS (.ipa / cài iPhone):** MacBook có cài Xcode 15+ và CocoaPods (`sudo gem install cocoapods`)
* *(Tùy chọn cho Firebase)* Node.js + Firebase CLI (`npm install -g firebase-tools`) và FlutterFire CLI (`dart pub global activate flutterfire_cli`)

---

## 2. Chạy thử ngay chế độ Offline (Chưa cần Firebase — 2 phút)

Mở Terminal tại thư mục `SoMit_Flutter`:

```bash
flutter pub get
flutter test
flutter run
```

* Nếu chưa có đủ file khung native (như icon launcher hoặc `Runner.xcodeproj` của iOS), chạy thêm 1 lệnh an toàn để Flutter tự sinh phần khung thiếu mà **không ghi đè mã nguồn trong `lib/`**:
```bash
flutter create --org com.somit --project-name so_mit --platforms=android,ios .
flutter pub get
```
* Ứng dụng chạy được **100% offline** ngay lập tức (dữ liệu lưu tại `so_mit_data.json` trên máy, có sẵn nút **Sao lưu / Khôi phục JSON** và **Gửi bảng giá / Gộp chốt ca qua Zalo**).

---

## 3. Build file APK cài trực tiếp lên điện thoại Android / Xiaomi (Redmi)

### Bước 3.1: Xuất file APK
```bash
flutter build apk --release
```
File cài đặt sẽ nằm tại: `build/app/outputs/flutter-apk/app-release.apk`. Copy file này qua Zalo hoặc cáp USB sang điện thoại.

### Bước 3.2: Bật quyền cài đặt APK ngoài CH Play (đặc biệt trên Xiaomi / Redmi)
1. Mở **Cài đặt (Settings)** -> **Ứng dụng (Apps)** -> **Quản lý ứng dụng** -> chọn ứng dụng dùng để mở file APK (VD: **Zalo** hoặc **Trình quản lý tệp**).
2. Chọn **Cài đặt ứng dụng từ nguồn không xác định (Install apps from unknown sources)** -> Bật **Cho phép**.
3. Nếu Android 13–15 báo **"Cài đặt bị hạn chế (Restricted setting)"**: Vào **Cài đặt** -> **Ứng dụng** -> chọn **Sổ Mít** -> bấm dấu **3 chấm (⋮)** góc phải trên cùng -> chọn **Cho phép cài đặt bị hạn chế (Allow restricted settings)**.
4. Nếu máy Xiaomi hiện cảnh báo **MIUI Optimization / Quét bảo mật**: Chờ đếm ngược 10 giây, tick đồng ý và chọn **Vẫn cài đặt**.

---

## 4. Cài lên iPhone (iOS) từ MacBook

1. Chạy `flutter create --org com.somit --project-name so_mit --platforms=ios .` (nếu chưa có thư mục `ios/Runner.xcodeproj`).
2. Vào thư mục `ios/` chạy `pod install`.
3. Mở `ios/Runner.xcworkspace` bằng **Xcode**.
4. Chọn target **Runner** -> tab **Signing & Capabilities** -> chọn **Team** là Apple ID của bạn và đổi **Bundle Identifier** thành mã duy nhất (VD: `com.giadinh.somit`).
5. Cắm iPhone vào MacBook, bấm nút **Run (▶)**.
6. Trên iPhone vào **Cài đặt -> Cài đặt chung -> Quản lý VPN & Thiết bị** -> bấm **Tin cậy (Trust)** Apple ID của bạn để mở app.

---

## 5. Cấu hình Firebase Free (Gói Spark — 0 đồng, Không cần thẻ)

### Bước 5.1: Tạo dự án Firebase miễn phí
1. Truy cập [https://console.firebase.google.com](https://console.firebase.google.com) -> **Add project** -> đặt tên (VD: `so-mit-gia-dinh`) -> giữ nguyên gói **Spark (Free)**.
2. Vào **Build -> Authentication -> Get started** -> bật **Email/Password**.
3. Vào **Build -> Firestore Database -> Create database** -> chọn khu vực **asia-southeast1 (Singapore)** để tốc độ nhanh nhất ở Việt Nam -> chọn **Start in production mode**.

### Bước 5.2: Dán bộ quy tắc phân quyền cứng (`firestore.rules`)
1. Trong **Firestore Database** -> tab **Rules**, xóa nội dung mặc định.
2. Copy toàn bộ nội dung file `firestore.rules` nằm sẵn trong thư mục gốc `SoMit_Flutter/firestore.rules` dán vào và bấm **Publish**.
   * *Quy tắc này chặn tuyệt đối tài khoản Nhân viên ở tầng Server: cấm đọc `depot_sales` (giá bán vựa lớn & lời/lỗ), cấm xóa phiếu, cấm sửa số ký/tiền sau khi xuất — chỉ cho tạo phiếu và đánh dấu hủy kèm lý do.*

### Bước 5.3: Gắn dự án Firebase vào app Flutter (1 lệnh tự động)
Chạy tại thư mục `SoMit_Flutter`:
```bash
firebase login
flutterfire configure
```
Chọn dự án Firebase vừa tạo và chọn 2 nền tảng **android**, **ios**. Lệnh này tự động tạo `google-services.json`, `GoogleService-Info.plist` và ghi đè `lib/firebase_options.dart` bằng khóa thật của bạn. Sau đó build lại APK/iOS.

### Bước 5.4: Tạo tài khoản Chủ Vựa & Nhân Viên
1. **Tài khoản Chủ Vựa (máy gia đình):** Mở app Sổ Mít -> chọn **Đăng nhập Đồng bộ Firebase** -> chuyển sang tab **Tạo mới Chủ vựa** -> nhập Email/Mật khẩu (VD: `chuvua@somit.vn`) -> App tự tạo mã vựa `shopId` và đẩy dữ liệu hiện có lên mây.
   * Vào tab **Loại mít -> Đồng bộ Firebase & Nhân viên** để bấm **Chép Mã Vựa (`shopId`)**.
2. **Tạo tài khoản cho máy Nhân Viên (làm 1 lần trên Firebase Console):**
   * Vào **Authentication -> Users -> Add user**: tạo email & mật khẩu riêng cho nhân viên (VD: `nhanvien1@somit.vn`), sau đó copy **User UID** của họ.
   * Vào **Firestore Database -> Data -> collection `users` -> Add document**:
     * **Document ID:** dán đúng **User UID** của nhân viên.
     * Thêm 4 trường (fields):
       * `email` (string): `nhanvien1@somit.vn`
       * `shopId` (string): dán **Mã Vựa (`shopId`)** của máy Chủ.
       * `role` (string): `staff`
       * `displayName` (string): `Anh Tuấn` (tên sẽ tự in lên Liên 2 Nội bộ).
3. Trên điện thoại nhân viên, mở **Sổ Mít** -> bấm **Đăng nhập Đồng bộ Firebase** bằng tài khoản `nhanvien1@somit.vn`. App tự khóa gọn còn 2 tab (**Bảng giá** & **Lập phiếu**) và tự đồng bộ ngầm mỗi khi có 4G/Wi-Fi.

---

## 6. Kiểm tra đồng bộ Offline-first

* Tắt Wi-Fi và 4G trên điện thoại nhân viên -> Cân mua và xuất Hóa đơn 2 liên bình thường -> Góc trên sẽ báo **"Mất mạng — Lưu tạm, tự đồng bộ khi có 4G/Wi-Fi"**.
* Bật lại 4G/Wi-Fi -> Trong 1–3 giây phiếu tự động bay lên Cloud Firestore và xuất hiện ngay trên máy Chủ vựa kèm cập nhật **Tạm lỗ / Tổng ký** theo thời gian thực.
