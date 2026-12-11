"""
Tạo phiếu trả lời trắc nghiệm dùng chung nhiều môn (cấu trúc 2025)
- Phần I  : 40 câu, A/B/C/D
- Phần II : 8 câu, mỗi câu 4 ý a-d, tô Đúng/Sai
- Phần III: 6 câu trả lời ngắn, 4 cột (dấu −, dấu phẩy, chữ số 0-9)
- Số báo danh 8 chữ số, mã đề 4 chữ số
Đầu ra: phieu_tra_loi.pdf (A4) + phieu_toa_do.json (tọa độ tâm từng ô, đơn vị mm,
gốc ở góc trên-trái trang, trục y hướng xuống).
"""
import json
from reportlab.pdfgen import canvas
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

PHIEN_BAN = "TN2025-DC-v2"
W, H = 210.0, 297.0
R = 2.0                      # bán kính ô tô (mm)
FONT, FONT_B = "DejaVu", "DejaVu-B"
pdfmetrics.registerFont(TTFont(FONT, "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"))
pdfmetrics.registerFont(TTFont(FONT_B, "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"))

SO_SBD, SO_MA_DE = 8, 4
SO_CAU_P1, SO_CAU_P2, SO_CAU_P3 = 40, 8, 6

c = canvas.Canvas("phieu_tra_loi.pdf", pagesize=(W * mm, H * mm))
c.setTitle("Phiếu trả lời trắc nghiệm " + PHIEN_BAN)
toa_do = {"phien_ban": PHIEN_BAN, "don_vi": "mm", "trang": [W, H], "ban_kinh_o": R}

# ---------- hàm vẽ (tọa độ mm, gốc trên-trái) ----------
def P(x, y):
    return x * mm, (H - y) * mm

def text(x, y, s, size=7, bold=False, align="left", gray=0.0):
    c.setFillGray(gray)
    c.setFont(FONT_B if bold else FONT, size)
    X, Y = P(x, y)
    {"left": c.drawString, "center": c.drawCentredString, "right": c.drawRightString}[align](X, Y, s)
    c.setFillGray(0)

def rect(x, y, w, h, fill=False, lw=0.3, gray=None):
    c.setLineWidth(lw)
    if gray is not None:
        c.setFillGray(gray)
    X, Y = P(x, y + h)
    c.rect(X, Y, w * mm, h * mm, stroke=0 if fill else 1, fill=1 if (fill or gray is not None) else 0)
    c.setFillGray(0)

def line(x1, y1, x2, y2, lw=0.3, dash=None):
    c.setLineWidth(lw)
    c.setDash(*dash) if dash else c.setDash()
    c.line(*P(x1, y1), *P(x2, y2))
    c.setDash()

def bubble(x, y, label):
    """Vẽ ô tròn có chữ mờ bên trong, trả về [x, y] để ghi vào JSON."""
    c.setLineWidth(0.35)
    c.setStrokeGray(0.15)
    c.circle(*P(x, y), R * mm, stroke=1, fill=0)
    c.setStrokeGray(0)
    text(x, y + 0.9, label, size=5.6, align="center", gray=0.45)
    return [round(x, 2), round(y, 2)]

def section_bar(y, title):
    rect(16, y, 178, 5, gray=0.85, lw=0)
    text(18, y + 3.6, title, size=7.5, bold=True)

# ---------- marker định vị ----------
MK = 6.0
markers = {"tren_trai": [10, 10], "tren_phai": [200, 10],
           "duoi_trai": [10, 287], "duoi_phai": [200, 287]}
for (x, y) in markers.values():
    rect(x - MK / 2, y - MK / 2, MK, MK, fill=True)
# marker phụ giữa mép trái/phải (chống co giãn khi photo) + dấu định hướng
markers_phu = {"giua_trai": [10, 148.5], "giua_phai": [200, 148.5]}
for (x, y) in markers_phu.values():
    rect(x - 2, y - 2, 4, 4, fill=True)
dinh_huong = [19, 10]
rect(dinh_huong[0] - 1.5, dinh_huong[1] - 1.5, 3, 3, fill=True)
toa_do["marker"] = {"kich_thuoc": MK, **markers}
toa_do["marker_phu"] = {"kich_thuoc": 4, **markers_phu}
toa_do["dau_dinh_huong"] = {"kich_thuoc": 3, "tam": dinh_huong}

# ---------- phần đầu phiếu ----------
LOGO = "logo_truong.png"          # thay file này để đổi logo trường
import os
if os.path.exists(LOGO):
    lx, ly, lh = 16, 13.5, 15.5
    c.drawImage(LOGO, *P(lx, ly + lh), width=lh * 1.066 * mm, height=lh * mm,
                mask="auto", preserveAspectRatio=True, anchor="sw")
    tx = lx + lh * 1.066 + 2.5
else:
    tx = 16
text(tx, 21, "PHIẾU TRẢ LỜI TRẮC NGHIỆM", size=12, bold=True)
text(tx, 25.5, "Dùng chung cho các môn thi – theo cấu trúc đề từ năm 2025", size=6.5, gray=0.3)

def field(x, y, nhan, x_end, size=7.5):
    text(x, y, nhan, size=size)
    line(x + c.stringWidth(nhan, FONT, size) / mm + 1.5, y + 0.6, x_end, y + 0.6, lw=0.3, dash=(1, 1.5))

field(16, 34, "Kỳ thi / bài kiểm tra:", 114)
field(16, 39.5, "Môn thi:", 70)
field(72, 39.5, "Ngày thi:", 114)

# bảng giám thị 1, 2
def bang_ky(x, y, w, h, tieu_de):
    """Ô ký tên: tiêu đề, khoảng ký, dòng họ tên."""
    rect(x, y, w, 4.5, gray=0.9, lw=0)
    rect(x, y, w, h, lw=0.3)
    text(x + w / 2, y + 3.3, tieu_de, size=6.8, bold=True, align="center")
    text(x + 1.5, y + 7.8, "Chữ ký:", size=6.2, gray=0.3)
    field(x + 1.5, y + h - 1.8, "Họ tên:", x + w - 1.5, size=6.2)

bang_ky(16, 43, 49, 22, "GIÁM THỊ 1")
bang_ky(65, 43, 49, 22, "GIÁM THỊ 2")
# hướng dẫn tô
rect(16, 68, 98, 9.5, lw=0.3)
text(18, 71.6, "Dùng bút chì 2B hoặc bút mực đen tô kín ô tròn. Không gạch xóa,", size=6.2)
text(18, 75.4, "không làm bẩn, nhàu phiếu.   Tô đúng:", size=6.2)
c.circle(*P(66.5, 74.8), R * mm, stroke=1, fill=1)
text(70.5, 75.4, "Tô sai:", size=6.2)
c.circle(*P(80.5, 74.8), R * mm, stroke=1, fill=0); line(79, 76.3, 82, 73.3, lw=0.6)
c.circle(*P(86.5, 74.8), R * mm, stroke=1, fill=0); text(86.5, 75.9, "✓", size=7, align="center")
c.circle(*P(92.5, 74.8), 1.0 * mm, stroke=0, fill=1); c.circle(*P(92.5, 74.8), R * mm, stroke=1, fill=0)

def digit_grid(x0, so_cot, nhan, pitch=4.8):
    """Lưới tô chữ số 0-9 theo cột, có ô viết số ở trên."""
    w = so_cot * pitch + 3
    text(x0 + w / 2, 18.5, nhan, size=7, bold=True, align="center")
    rect(x0, 20, w, 56)
    cols = []
    for j in range(so_cot):
        cx = x0 + 1.5 + pitch / 2 + j * pitch
        rect(cx - 2.1, 21, 4.2, 5, lw=0.3)            # ô viết số
        cot = {}
        for d in range(10):
            cot[str(d)] = bubble(cx, 30 + d * 4.5, str(d))
        cols.append(cot)
    return cols

toa_do["so_bao_danh"] = digit_grid(119, SO_SBD, "SỐ BÁO DANH")
toa_do["ma_de"] = digit_grid(165, SO_MA_DE, "MÃ ĐỀ", pitch=6.2)

# ---------- PHẦN I ----------
section_bar(80, "PHẦN I. Câu trắc nghiệm nhiều phương án lựa chọn – mỗi câu chỉ tô 1 phương án")
p1 = []
BW = 44.5
for k in range(4):
    bx = 16 + k * BW
    rect(bx + 0.5, 86, BW - 1, 53)
    for ci, ch in enumerate("ABCD"):
        text(bx + 14 + ci * 6.5, 90, ch, size=7, bold=True, align="center")
    for i in range(10):
        cau = k * 10 + i + 1
        y = 94 + i * 4.6 + (1.2 if i >= 5 else 0)
        text(bx + 7, y + 1.0, str(cau), size=7, bold=True, align="right")
        p1.append({"cau": cau, "o": {ch: bubble(bx + 14 + ci * 6.5, y, ch) for ci, ch in enumerate("ABCD")}})
    line(bx + 2, 115.3, bx + BW - 2, 115.3, lw=0.2, dash=(1, 1))
toa_do["phan_1"] = p1

# ---------- PHẦN II ----------
section_bar(142, "PHẦN II. Câu trắc nghiệm đúng sai – mỗi ý tô Đúng hoặc Sai")
p2 = []
BW2 = 178 / SO_CAU_P2
for k in range(SO_CAU_P2):
    bx = 16 + k * BW2
    rect(bx + 0.4, 148, BW2 - 0.8, 28)
    text(bx + BW2 / 2, 151.5, f"Câu {k + 1}", size=7, bold=True, align="center")
    text(bx + 10.5, 155.3, "Đúng", size=5.2, align="center")
    text(bx + 17, 155.3, "Sai", size=5.2, align="center")
    y_cau = {}
    for i, yy in enumerate("abcd"):
        y = 159.5 + i * 4.6
        text(bx + 4.2, y + 1.0, yy + ")", size=6.8, bold=True, align="center")
        y_cau[yy] = {"D": bubble(bx + 10.5, y, "Đ"), "S": bubble(bx + 17, y, "S")}
    p2.append({"cau": k + 1, "y": y_cau})
toa_do["phan_2"] = p2

# ---------- PHẦN III ----------
section_bar(179, "PHẦN III. Câu trắc nghiệm trả lời ngắn – viết đáp số vào ô rồi tô tương ứng (tối đa 4 kí tự)")
p3 = []
BW3 = 178 / SO_CAU_P3
for k in range(SO_CAU_P3):
    bx = 16 + k * BW3
    rect(bx + 0.4, 185, BW3 - 0.8, 68)
    text(bx + BW3 / 2, 188.6, f"Câu {k + 1}", size=7, bold=True, align="center")
    cols = []
    for j in range(4):
        cx = bx + 7.2 + j * 5.2
        rect(cx - 2.2, 190.3, 4.4, 5, lw=0.3)
        cot = {}
        if j == 0:
            cot["-"] = bubble(cx, 199.5, "−")
        if j in (1, 2):
            cot[","] = bubble(cx, 204, ",")
        for d in range(10):
            cot[str(d)] = bubble(cx, 208.5 + d * 4.4, str(d))
        cols.append(cot)
    p3.append({"cau": k + 1, "cot": cols})
toa_do["phan_3"] = p3

# ---------- chân phiếu: điểm + giám khảo ----------
text(16, 256.5, "Lưu ý: “−” chỉ tô ở cột 1; dấu phẩy chỉ tô ở cột 2 hoặc 3. Ví dụ −1,5 → cột 1 “−”, cột 2 “1”, cột 3 “,”, cột 4 “5”. "
     "Môn không dùng hết số câu thì để trống phần thừa.", size=5.4, gray=0.25)
yb, hb = 259, 22.5
rect(16, yb, 70, 4.5, gray=0.9, lw=0)
rect(16, yb, 70, hb, lw=0.3)
text(51, yb + 3.3, "ĐIỂM BÀI THI", size=6.8, bold=True, align="center")
text(18, yb + 10.5, "Bằng số:", size=6.8)
rect(30, yb + 6.3, 18, 6.5, lw=0.4)
field(18, yb + 18.8, "Bằng chữ:", 84, size=6.8)
bang_ky(86, yb, 54, hb, "GIÁM KHẢO 1")
bang_ky(140, yb, 54, hb, "GIÁM KHẢO 2")
text(194, 283.6, f"Mẫu phiếu {PHIEN_BAN}", size=5, align="right", gray=0.4)

c.showPage()
c.save()
with open("phieu_toa_do.json", "w", encoding="utf-8") as f:
    json.dump(toa_do, f, ensure_ascii=False, indent=1)
print("Đã tạo phieu_tra_loi.pdf và phieu_toa_do.json")
