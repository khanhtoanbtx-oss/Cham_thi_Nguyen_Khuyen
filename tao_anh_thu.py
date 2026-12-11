"""
Tạo ảnh phiếu đã tô GIẢ LẬP (khi chưa có phiếu in thật) để thử chương trình chấm.
Mỗi ảnh: tô ngẫu nhiên kiểu bút chì, rồi giả lập chụp điện thoại (nghiêng, xoay,
bóng đổ, sáng không đều, mờ, nhiễu, nén JPEG). Có phiếu chụp ngược 180°.

    python3 tao_anh_thu.py --so-phieu 30 --mon Toan --ra anh_thu
Sinh ra: anh_thu/*.jpg, anh_thu/dap_an_thu.xlsx, anh_thu/dap_an_that.json (đáp án thí sinh thật để đối chiếu)
"""
import argparse
import json
import os
import random

import cv2
import numpy as np
import pymupdf
from openpyxl import Workbook

from cham_diem import cot_dap_an, nap_mon

DPI = 200
K = DPI / 25.4


def render_phieu():
    pix = pymupdf.open("phieu_tra_loi.pdf")[0].get_pixmap(dpi=DPI)
    img = np.frombuffer(pix.samples, np.uint8).reshape(pix.h, pix.w, pix.n)
    return cv2.cvtColor(img, cv2.COLOR_RGB2BGR if pix.n == 3 else cv2.COLOR_RGBA2BGR)


def to_o(img, xy, rng, kieu="chuan"):
    """Tô 1 ô kiểu bút chì: hơi lệch, không tròn đều, có vân."""
    x, y = xy[0] * K, xy[1] * K
    r = 2.0 * K
    ox, oy = rng.normal(0, 0.12 * K, 2)
    mau = {"chuan": rng.uniform(25, 85), "nhat": rng.uniform(95, 125), "tay": rng.uniform(195, 215)}[kieu]
    b = int(r * 1.6)                                  # chỉ xử lý vùng quanh ô
    x0, y0 = int(x) - b, int(y) - b
    roi = img[y0:y0 + 2 * b, x0:x0 + 2 * b]
    lop = np.zeros(roi.shape[:2], np.uint8)
    for _ in range(3):
        rx, ry = r * rng.uniform(0.85, 1.08), r * rng.uniform(0.85, 1.08)
        cv2.ellipse(lop, (int(x - x0 + ox), int(y - y0 + oy)), (int(rx), int(ry)), rng.uniform(0, 180), 0, 360, 255, -1)
    van = rng.normal(0, 18, roi.shape[:2])
    m = lop > 0
    for ch in range(3):
        kenh = roi[..., ch].astype(np.float32)
        kenh[m] = np.minimum(kenh[m], np.clip(mau + van[m], 0, 255))
        roi[..., ch] = kenh.astype(np.uint8)


def chu_tay(img, xy_o, s):
    """Viết tay giả lập vào ô viết số."""
    for j, ch in enumerate(s):
        x, y = xy_o[j]
        cv2.putText(img, ch, (int((x - 1.3) * K), int((y + 1.6) * K)), cv2.FONT_HERSHEY_SIMPLEX,
                    0.9, (90, 40, 30), 2, cv2.LINE_AA)


def chup_gia_lap(img, rng, nguoc=False):
    h, w = img.shape[:2]
    if nguoc:
        img = cv2.rotate(img, cv2.ROTATE_180)
    # đặt lên mặt bàn
    pad = int(0.15 * w)
    nen = np.full((h + 2 * pad, w + 2 * pad, 3), rng.integers(60, 150, 3), np.uint8)
    nen = cv2.add(nen, rng.integers(0, 25, nen.shape, dtype=np.uint8))
    nen[pad:pad + h, pad:pad + w] = img
    H0, W0 = nen.shape[:2]
    # phối cảnh + xoay
    src = np.float32([[pad, pad], [pad + w, pad], [pad + w, pad + h], [pad, pad + h]])
    goc = np.deg2rad(rng.uniform(-10, 10))
    c, s = np.cos(goc), np.sin(goc)
    tam = np.array([W0 / 2, H0 / 2])
    dst = []
    for p in src:
        q = tam + np.array([[c, -s], [s, c]]) @ (p - tam)
        dst.append(q + rng.normal(0, 0.035 * w, 2))
    dst = np.float32(dst)
    out_w, out_h = 3000, 4000
    dst -= dst.min(0) - [rng.uniform(40, 200), rng.uniform(40, 200)]
    sc = min((out_w - 80) / dst[:, 0].max(), (out_h - 80) / dst[:, 1].max()) * rng.uniform(0.85, 1.0)
    dst *= sc
    M = cv2.getPerspectiveTransform(src, dst)
    anh = cv2.warpPerspective(nen, M, (out_w, out_h), borderMode=cv2.BORDER_REPLICATE)
    # ánh sáng không đều + bóng đổ
    yy, xx = np.mgrid[0:out_h, 0:out_w].astype(np.float32)
    g = 1 - rng.uniform(0.1, 0.35) * ((xx * rng.uniform(-1, 1) + yy * rng.uniform(-1, 1)) / out_h + 1) / 2
    if rng.random() < 0.6:
        cx, cy = rng.uniform(0, out_w), rng.uniform(0, out_h)
        bong = np.exp(-(((xx - cx) / (out_w * 0.35)) ** 2 + ((yy - cy) / (out_h * 0.25)) ** 2))
        g *= 1 - rng.uniform(0.2, 0.45) * bong
    anh = np.clip(anh.astype(np.float32) * g[..., None], 0, 255)
    anh += rng.normal(0, rng.uniform(2, 7), anh.shape)
    anh = np.clip(anh, 0, 255).astype(np.uint8)
    k = rng.choice([0, 3, 5])
    if k:
        anh = cv2.GaussianBlur(anh, (k, k), 0)
    return anh


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--so-phieu", type=int, default=30)
    ap.add_argument("--mon", default="Toan")
    ap.add_argument("--ra", default="anh_thu")
    ap.add_argument("--seed", type=int, default=7)
    a = ap.parse_args()
    rng = np.random.default_rng(a.seed)
    random.seed(a.seed)
    mon = nap_mon(a.mon)
    td = json.load(open("phieu_toa_do.json", encoding="utf-8"))
    goc = render_phieu()
    os.makedirs(a.ra, exist_ok=True)

    # đáp án đúng cho 3 mã đề
    ma_de = ["0101", "0102", "0213"]
    da = {}
    for m in ma_de:
        da[m] = {"p1": [random.choice("ABCD") for _ in range(mon["phan_1"])],
                 "p2": ["".join(random.choice("ĐS") for _ in range(4)) for _ in range(mon["phan_2"])],
                 "p3": [random.choice(["12", "-1,5", "0,25", "2026", "7", "-36", "3,14", "1,8"])
                        for _ in range(mon["phan_3"])]}
    wb = Workbook()
    ws = wb.active
    ws.title = "Đáp án"
    ws.append(["Mã đề"] + cot_dap_an(mon))
    for m in ma_de:
        ws.append([m] + da[m]["p1"] + da[m]["p2"] + da[m]["p3"])
        ws.cell(ws.max_row, 1).number_format = "@"
    wb.save(os.path.join(a.ra, "dap_an_thu.xlsx"))

    that = {}
    for n in range(1, a.so_phieu + 1):
        img = goc.copy()
        m = random.choice(ma_de)
        sbd = "".join(random.choice("0123456789") for _ in range(8))
        gioi = rng.uniform(0.4, 0.95)            # học lực: xác suất làm đúng
        kieu = lambda: "nhat" if rng.random() < 0.03 else "chuan"
        for j, d in enumerate(sbd):
            to_o(img, td["so_bao_danh"][j][d], rng, kieu())
        for j, d in enumerate(m):
            to_o(img, td["ma_de"][j][d], rng, kieu())
        chu_tay(img, [(c["0"][0], 23.5) for c in td["so_bao_danh"]], sbd)
        chu_tay(img, [(c["0"][0], 23.5) for c in td["ma_de"]], m)

        p1 = []
        for i in range(mon["phan_1"]):
            r = rng.random()
            if r < 0.04:
                p1.append("")                        # bỏ trống
                continue
            ch = da[m]["p1"][i] if rng.random() < gioi else random.choice("ABCD")
            if rng.random() < 0.05:                  # tô rồi tẩy, chọn lại
                to_o(img, td["phan_1"][i]["o"][random.choice("ABCD")], rng, "tay")
            to_o(img, td["phan_1"][i]["o"][ch], rng, kieu())
            p1.append(ch)
        if rng.random() < 0.15:                      # một câu tô 2 đáp án
            i = int(rng.integers(0, mon["phan_1"]))
            khac = random.choice([c for c in "ABCD" if c != p1[i]])
            to_o(img, td["phan_1"][i]["o"][khac], rng)
            p1[i] = "X" if p1[i] else khac
        p2 = []
        for i in range(mon["phan_2"]):
            s = ""
            for j, y in enumerate("abcd"):
                v = da[m]["p2"][i][j] if rng.random() < gioi else random.choice("ĐS")
                to_o(img, td["phan_2"][i]["y"][y]["D" if v == "Đ" else "S"], rng, kieu())
                s += v
            p2.append(s)
        p3 = []
        for i in range(mon["phan_3"]):
            v = da[m]["p3"][i] if rng.random() < gioi else random.choice(["5", "-2", "0,5", "100"])
            for j, ch in enumerate(v):
                to_o(img, td["phan_3"][i]["cot"][j][ch], rng, kieu())
            chu_tay(img, [(c["0"][0], 193.5) for c in td["phan_3"][i]["cot"]], v)
            p3.append(v)

        nguoc = n % 10 == 0
        anh = chup_gia_lap(img, rng, nguoc)
        ten = f"phieu_{n:03d}.jpg"
        cv2.imwrite(os.path.join(a.ra, ten), anh, [cv2.IMWRITE_JPEG_QUALITY, int(rng.integers(65, 90))])
        that[ten] = {"sbd": sbd, "ma_de": m, "p1": p1, "p2": p2, "p3": p3}
    json.dump(that, open(os.path.join(a.ra, "dap_an_that.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"Đã tạo {a.so_phieu} ảnh trong {a.ra}/ (kèm {a.ra}/dap_an_thu.xlsx)")


if __name__ == "__main__":
    main()
