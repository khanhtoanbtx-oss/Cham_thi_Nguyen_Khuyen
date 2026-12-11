# Bước 1 – Phiếu trả lời trắc nghiệm dùng chung (mẫu TN2025-DC-v2)

| File | Nội dung |
|---|---|
| `phieu_tra_loi.pdf` | Phiếu A4 để in (in 100%, **không** chọn "Fit to page") |
| `phieu_toa_do.json` | Tọa độ tâm của 602 ô tô + 4 marker góc, 2 marker phụ, dấu định hướng (mm, gốc trên-trái, y hướng xuống) |
| `mon_thi.json` | Số câu dùng và thang điểm cho từng môn |
| `tao_phieu.py` | Script sinh lại PDF + JSON (sửa bố cục ở đây rồi chạy `python3 tao_phieu.py`) |
| `xem_truoc.png` | Ảnh xem trước |
| `logo_truong.png` | Logo in trên phiếu (thay file này để đổi logo) |

Cấu trúc: SBD 8 số, mã đề 4 số; Phần I 40 câu (A–D); Phần II 8 câu × 4 ý (Đúng/Sai);
Phần III 6 câu × 4 cột (“−” cột 1, “,” cột 2–3, chữ số 0–9).

Cấu trúc JSON:
- `so_bao_danh[cot]["0".."9"] = [x, y]`, `ma_de` tương tự
- `phan_1[i] = {cau, o: {A,B,C,D: [x,y]}}`
- `phan_2[i] = {cau, y: {a..d: {D: [x,y], S: [x,y]}}}`
- `phan_3[i] = {cau, cot: [ {"-"?, ","?, "0".."9": [x,y]} ×4 ]}`

Khi chấm (bước 2): tìm 4 marker góc → nắn ảnh về khung 210×297 mm (ví dụ 10 px/mm)
dùng tâm marker trong JSON → đo độ đen trong bán kính `ban_kinh_o` quanh từng tọa độ.

---

# Bước 2 – Chương trình chấm (Python + OpenCV)

Cài thư viện một lần: `pip install opencv-python-headless numpy openpyxl pymupdf`

| File | Nội dung |
|---|---|
| `doc_phieu.py` | Đọc 1 ảnh: tìm marker → nắn phối cảnh → tự xoay nếu chụp ngược → hiệu chỉnh bằng marker giữa mép → cân bằng sáng → đo độ đen từng ô → ngưỡng tự động theo từng phiếu |
| `cham_diem.py` | Chấm cả thư mục ảnh theo môn + file đáp án Excel, xuất `ket_qua.xlsx` và ảnh kiểm tra |
| `dap_an_Toan.xlsx` | File đáp án mẫu (trống) cho môn Toán |
| `tao_anh_thu.py` | Tạo ảnh phiếu tô giả lập để thử khi chưa có phiếu thật |
| `kiem_tra_do_chinh_xac.py` | So kết quả đọc với đáp án thật của ảnh giả lập |

## Cách dùng
```bash
# 1. Tạo file đáp án mẫu, mở Excel điền đáp án cho từng mã đề
python3 cham_diem.py --tao-mau --mon Toan --so-ma-de 4
# 2. Chấm cả thư mục ảnh
python3 cham_diem.py --mon Toan --dap-an dap_an_Toan.xlsx --anh thu_muc_anh --ra ket_qua.xlsx
```
Mã môn: Toan, Vat_li, Hoa_hoc, Sinh_hoc, Lich_su, Dia_li, GDKT_PL, Tin_hoc, Cong_nghe, Ngoai_ngu.

## File kết quả
- Sheet **Kết quả**: SBD, mã đề, điểm từng phần, tổng điểm. Hàng **vàng** = cần giáo viên xem lại
  (ô tô mờ/lưng chừng, SBD/mã đề đọc không hợp lệ); hàng **đỏ** = không đọc được ảnh hoặc không có đáp án mã đề.
- Sheet **Chi tiết**: câu trả lời của từng thí sinh, ô xanh = đúng, đỏ = sai
  (`X` = tô nhiều đáp án, trống = bỏ trống; phần II hiện dạng `ĐS_Đ`).
- Thư mục **anh_kiem_tra/**: ảnh đã nắn, khoanh **xanh lá** = tô đúng, **đỏ** = tô sai,
  **xanh dương** = đáp án đúng mà thí sinh không chọn.

## Kết quả thử trên ảnh giả lập
100 ảnh Toán + 8 ảnh Ngoại ngữ (chụp nghiêng ±10°, phối cảnh, 10% chụp ngược, bóng đổ, mờ, nhiễu, JPEG 65–90,
tô bút chì không đều, có vết tẩy, có câu tô 2 đáp án): **đọc đúng 100%**, điểm khớp 100%, ~0,25 giây/phiếu.
Ảnh giả lập không thay được ảnh thật – cần thử lại với phiếu in và điện thoại thật.

## Lưu ý khi chụp
- Chụp đủ 4 ô vuông góc trong khung hình, phiếu nằm trên nền tối hơn giấy càng tốt.
- In phiếu ở tỉ lệ 100%. Tránh để bóng tay/điện thoại che các ô vuông góc.

---

# Bước 3 – App điện thoại (thư mục `app/`)

Xem [app/README.md](app/README.md). Tóm tắt:
- Flutter, một bộ code cho Android + iPhone; phần đọc phiếu viết lại bằng Dart thuần.
- Kiểm thử: đọc đúng 20/20 ảnh giả lập ở cả hướng thẳng và xoay 90° (40/40 lượt);
  điểm khớp từng phiếu với bản Python; đọc được file Excel do Python/Excel tạo; ~0,2 giây/phiếu trên máy tính.
- GitHub Actions tự build APK Android và bản iOS (chưa ký) khi đẩy code.

## Bản web (cho giáo viên dùng iPhone – miễn phí)
- Cùng code với app; kiểm thử tự động trên trình duyệt: tạo kỳ thi → nhập đáp án Excel → chấm ảnh
  có sẵn và ảnh "chụp" → xem kết quả → xuất Excel → tải lại trang vẫn còn dữ liệu. Điểm khớp bản Python.
- Đưa lên mạng bằng GitHub Pages (workflow `web.yml`) hoặc Cloudflare Pages/Netlify.
- Trên iPhone: Safari → Chia sẻ → "Thêm vào MH chính". Nên xuất Excel sau mỗi buổi chấm.
