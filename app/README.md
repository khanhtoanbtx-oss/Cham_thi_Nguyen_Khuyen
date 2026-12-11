# App "Chấm thi NK" (Flutter – Android & iPhone)

Một bộ code chạy trên cả Android và iOS. Phần đọc phiếu viết bằng **Dart thuần** (không dùng
thư viện native), chuyển 1-1 từ bản Python `doc_phieu.py`, nên chạy giống hệt nhau trên mọi máy
và kiểm thử được trên máy tính.

## Chức năng
- **Kỳ thi**: tạo kỳ thi, chọn môn (số câu/thang điểm theo `assets/mon_thi.json`).
- **Đáp án**: nhập từng mã đề (chọn A–D, Đ/S, gõ đáp số; có **nhập nhanh** cả chuỗi "ABCD..."),
  hoặc **nhập từ Excel** (cùng định dạng với bản Python), tải **file Excel mẫu**.
- **Chấm bằng camera**: tự dò 4 ô vuông góc trên khung hình, giữ yên ~0,5 giây là **tự chụp**
  (có thể tắt tự chụp, bật đèn). Kết quả hiện ngay: điểm, ảnh khoanh màu, cảnh báo.
- **Chấm hàng loạt từ ảnh có sẵn** (chọn nhiều ảnh một lúc).
- **Xem lại và sửa tay**: chạm vào câu để sửa, sửa SBD/mã đề; bài có cảnh báo được gắn cờ cam;
  báo trùng SBD.
- **Xuất Excel** (sheet Kết quả + Chi tiết) và chia sẻ qua Zalo/email/Drive...

## Bản web (cho iPhone, miễn phí)
Cùng một bộ code, build thêm cho trình duyệt: `flutter build web --release --no-web-resources-cdn`.
- Chụp phiếu: mở thẳng **camera gốc của máy** (lấy nét tốt hơn), chụp xong tự chấm.
- Dữ liệu lưu trong trình duyệt (IndexedDB), xuất Excel = **tải file về** (iPhone: lưu vào app Tệp).
- Trên iPhone: mở bằng Safari → nút Chia sẻ → **"Thêm vào MH chính"** để dùng như app.
- Chấm ~2 giây/ảnh trên máy tính, điện thoại có thể chậm hơn.
- **Lưu ý:** Safari có thể xóa dữ liệu của trang web nếu lâu không mở (khoảng 7 ngày) –
  nên thêm vào màn hình chính và **xuất Excel sau mỗi buổi chấm**.

## Cấu trúc
```
lib/omr/        đọc phiếu: anh_xam (xử lý ảnh), hinh_hoc (phối cảnh), doc_phieu (quy trình), mau_phieu
lib/cham/       cham_diem: môn thi, đáp án, chấm điểm theo quy chế 2025
lib/du_lieu/    kho (dữ liệu), xu_ly (chạy đọc phiếu), excel_io
lib/nen_tang/   phần khác nhau điện thoại/web: lưu trữ (file/IndexedDB), chọn ảnh, chia sẻ/tải file
lib/giao_dien/  các màn hình
test/           kiểm thử đọc phiếu + chấm điểm (so với kết quả bản Python)
test_giao_dien/ chụp ảnh giao diện để xem bố cục
```

## Lệnh thường dùng
```bash
flutter pub get
flutter test                      # kiểm thử
flutter run                       # chạy trên điện thoại cắm cáp / máy ảo
flutter build apk --release       # file cài Android: build/app/outputs/flutter-apk/app-release.apk
flutter build ios --release       # cần máy Mac + Xcode + tài khoản Apple Developer để ký
```
Khi đẩy code lên GitHub:
- `.github/workflows/build_app.yml` tự kiểm thử, build APK Android + bản iOS chưa ký (tab **Actions → Artifacts**).
- `.github/workflows/web.yml` build bản web và đưa lên **GitHub Pages** (bật một lần: Settings → Pages →
  Source: GitHub Actions). GitHub Pages miễn phí với repo **công khai**; repo riêng tư cần gói trả phí –
  khi đó có thể dùng dịch vụ miễn phí khác như Cloudflare Pages hoặc Netlify (kết nối repo, thư mục
  build `app/build/web`).

## Lưu ý phát hành
- **Android**: APK hiện ký bằng khóa debug – cài thử trực tiếp được (bật "Cài ứng dụng không rõ nguồn").
  Muốn đưa lên Google Play cần tạo khóa ký riêng (keystore) và tài khoản Google Play Console.
- **iPhone**: Apple không cho cài app chưa ký. Cần tài khoản Apple Developer (99 USD/năm) để phát
  hành qua TestFlight/App Store, hoặc dùng máy Mac + Xcode để cài thử lên iPhone của mình.
- Mã định danh app đang là `vn.nguyenkhuyen.cham_thi_nk` – đổi trước khi phát hành nếu cần.
