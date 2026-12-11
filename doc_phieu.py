"""
Đọc một ảnh chụp phiếu trả lời (mẫu TN2025-DC) và trả về các ô đã tô.

Quy trình:
 1. Tìm 4 ô vuông đen ở 4 góc -> nắn phối cảnh về khung chuẩn 210x297 mm.
 2. Kiểm tra dấu định hướng; nếu phiếu bị chụp ngược thì xoay 180°.
 3. Tinh chỉnh bằng 2 ô vuông phụ giữa mép (chống co giãn khi photo).
 4. Cân bằng sáng, đo độ đen trong từng ô tròn theo tọa độ trong phieu_toa_do.json.
 5. Chọn ngưỡng tô tự động cho từng phiếu, giải mã SBD, mã đề, phần I, II, III.
"""
import json
import os
import cv2
import numpy as np

THU_MUC = os.path.dirname(os.path.abspath(__file__))
PX = 10.0  # số pixel trên 1 mm của ảnh đã nắn


class LoiDocPhieu(Exception):
    pass


def nap_toa_do(duong_dan=None):
    with open(duong_dan or os.path.join(THU_MUC, "phieu_toa_do.json"), encoding="utf-8") as f:
        return json.load(f)


# ---------------------------------------------------------------- tìm marker
def _ung_vien_marker(gray):
    """Các vùng gần vuông, tô đặc màu đen."""
    h, w = gray.shape
    blur = cv2.GaussianBlur(gray, (5, 5), 0)
    bw = cv2.adaptiveThreshold(blur, 255, cv2.ADAPTIVE_THRESH_MEAN_C, cv2.THRESH_BINARY_INV,
                               int(max(w, h) / 25) | 1, 15)
    bw = cv2.morphologyEx(bw, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    cnts, _ = cv2.findContours(bw, cv2.RETR_LIST, cv2.CHAIN_APPROX_SIMPLE)  # LIST: marker có thể nằm trong viền mép giấy
    out = []
    min_area = (max(w, h) / 297 * 3.0) ** 2   # nhỏ nhất ~3 mm
    for c in cnts:
        a = cv2.contourArea(c)
        if a < min_area or a > w * h * 0.01:
            continue
        (cx, cy), (rw, rh), _ = cv2.minAreaRect(c)
        if min(rw, rh) == 0 or max(rw, rh) / min(rw, rh) > 1.35:
            continue
        if a / (rw * rh) < 0.8:                      # phải gần như vuông đặc
            continue
        hull = cv2.convexHull(c)
        if a / max(cv2.contourArea(hull), 1) < 0.9:
            continue
        mask = np.zeros_like(gray)
        cv2.drawContours(mask, [c], -1, 255, -1)
        if cv2.mean(gray, mask)[0] > 110:            # bên trong phải tối
            continue
        out.append((cx, cy, a))
    return out


def _chon_4_goc(cands):
    if len(cands) < 4:
        raise LoiDocPhieu("Không tìm thấy đủ 4 ô vuông định vị ở góc phiếu")
    pts = np.array([(x, y) for x, y, _ in cands], np.float32)
    areas = np.array([a for _, _, a in cands])
    # 4 góc = điểm xa tâm nhất theo 4 hướng chéo, ưu tiên ô lớn
    big = areas >= np.sort(areas)[-4] * 0.6    # bỏ marker phụ (nhỏ hơn) và dấu định hướng
    P = pts[big] if big.sum() >= 4 else pts
    s, d = P.sum(1), P[:, 0] - P[:, 1]
    tl, br = P[np.argmin(s)], P[np.argmax(s)]
    tr, bl = P[np.argmax(d)], P[np.argmin(d)]
    quad = np.array([tl, tr, br, bl], np.float32)
    if len({tuple(q) for q in quad}) < 4:
        raise LoiDocPhieu("Không xác định được 4 góc phiếu")
    return quad


def _homography(src, dst):
    H, _ = cv2.findHomography(np.float32(src), np.float32(dst))
    return H


def _vi_tri_marker_chuan(td):
    m = td["marker"]
    return np.float32([m["tren_trai"], m["tren_phai"], m["duoi_phai"], m["duoi_trai"]]) * PX


def _trong_tam_vung_toi(warp_gray, cx, cy, ban_kinh):
    """Tìm tâm vùng đen quanh (cx, cy) trong ảnh đã nắn; None nếu không có."""
    x0, y0 = int(cx - ban_kinh), int(cy - ban_kinh)
    roi = warp_gray[max(y0, 0):int(cy + ban_kinh), max(x0, 0):int(cx + ban_kinh)]
    if roi.size == 0:
        return None
    _, bw = cv2.threshold(roi, 0, 255, cv2.THRESH_BINARY_INV | cv2.THRESH_OTSU)
    n, lab, stats, cen = cv2.connectedComponentsWithStats(bw)
    if n < 2:
        return None
    i = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
    return cen[i][0] + max(x0, 0), cen[i][1] + max(y0, 0)


def nan_phieu(img, td):
    """Trả về ảnh xám đã nắn (2100x2970 px)."""
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY) if img.ndim == 3 else img
    scale = 1.0
    if max(gray.shape) > 2600:                       # thu nhỏ ảnh quá lớn cho nhanh
        scale = 2600 / max(gray.shape)
        gray_s = cv2.resize(gray, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)
    else:
        gray_s = gray
    quad = _chon_4_goc(_ung_vien_marker(gray_s)) / scale
    W, Hh = int(td["trang"][0] * PX), int(td["trang"][1] * PX)
    dst = _vi_tri_marker_chuan(td)

    def warp(q):
        H = _homography(q, dst)
        return cv2.warpPerspective(gray, H, (W, Hh), flags=cv2.INTER_LINEAR,
                                   borderValue=255), H

    warped, H = warp(quad)
    # --- kiểm tra định hướng (phiếu bị chụp ngược 180°)
    dh = np.array(td["dau_dinh_huong"]["tam"]) * PX
    def toi(p):
        r = int(1.0 * PX)
        return warped[int(p[1]) - r:int(p[1]) + r, int(p[0]) - r:int(p[0]) + r].mean()
    dh_nguoc = np.array([W - dh[0], Hh - dh[1]])
    if toi(dh) > 128 and toi(dh_nguoc) < 128:
        quad = quad[[2, 3, 0, 1]]
        warped, H = warp(quad)
    elif toi(dh) > 128:
        raise LoiDocPhieu("Không thấy dấu định hướng – có thể không phải mẫu phiếu này")

    # --- tinh chỉnh bằng marker phụ giữa mép
    src, dstp = list(dst), list(dst)
    for k in ("giua_trai", "giua_phai"):
        p = np.array(td["marker_phu"][k]) * PX
        c = _trong_tam_vung_toi(warped, p[0], p[1], 5 * PX)
        if c is not None and np.hypot(c[0] - p[0], c[1] - p[1]) < 4 * PX:
            src.append(c)
            dstp.append(p)
    # 4 góc đã nằm đúng chỗ trong ảnh nắn, thêm 2 điểm giữa để hiệu chỉnh
    if len(src) > 4:
        Hr, _ = cv2.findHomography(np.float32(src), np.float32(dstp))
        warped = cv2.warpPerspective(warped, Hr, (W, Hh), borderValue=255)
    return warped


# ---------------------------------------------------------------- đo ô tô
def _can_bang_sang(warped):
    """Chia cho nền (ảnh làm mờ mạnh) để khử bóng, sáng không đều."""
    nen = cv2.morphologyEx(warped, cv2.MORPH_CLOSE, np.ones((41, 41), np.uint8))
    nen = cv2.GaussianBlur(nen, (0, 0), 15)
    norm = cv2.divide(warped.astype(np.float32), nen.astype(np.float32) + 1, scale=1.0)
    return np.clip(norm, 0, 1)


def _do_den(norm, x, y, r_px, mask_cache={}):
    xi, yi = int(round(x * PX)), int(round(y * PX))
    r = int(r_px)
    roi = norm[yi - r:yi + r + 1, xi - r:xi + r + 1]
    if r not in mask_cache:
        yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
        mask_cache[r] = (xx ** 2 + yy ** 2) <= r ** 2
    m = mask_cache[r]
    if roi.shape != m.shape:
        return 0.0
    return float(1.0 - roi[m].mean())


def _nguong(scores):
    """Ngưỡng tô tự động cho từng phiếu: Otsu tách cụm trống/tô, đồng thời không thấp hơn
    45% độ đen trung vị của các ô tô rõ (để vết tẩy, bóng mờ không bị tính là tô)."""
    s = np.array(scores)
    v = np.clip(s * 255, 0, 255).astype(np.uint8).reshape(-1, 1)
    t, _ = cv2.threshold(v, 0, 255, cv2.THRESH_BINARY | cv2.THRESH_OTSU)
    t = t / 255.0
    ro = s[s >= 0.5]
    if len(ro) >= 5:
        t = max(t, 0.45 * float(np.median(ro)))
    return float(np.clip(t, 0.30, 0.55))


def doc_phieu(img, td=None):
    td = td or nap_toa_do()
    warped = nan_phieu(img, td)
    norm = _can_bang_sang(warped)
    r_px = td["ban_kinh_o"] * PX * 0.72           # chỉ đo phần lõi, tránh viền ô

    diem = {}                                      # key -> (x, y, độ đen)
    def do(key, xy):
        diem[key] = (xy[0], xy[1], _do_den(norm, xy[0], xy[1], r_px))
        return diem[key][2]

    sbd = [{d: do(f"sbd{j}_{d}", xy) for d, xy in col.items()} for j, col in enumerate(td["so_bao_danh"])]
    made = [{d: do(f"md{j}_{d}", xy) for d, xy in col.items()} for j, col in enumerate(td["ma_de"])]
    p1 = [{ch: do(f"p1_{q['cau']}_{ch}", xy) for ch, xy in q["o"].items()} for q in td["phan_1"]]
    p2 = [{y: {k: do(f"p2_{q['cau']}{y}_{k}", xy) for k, xy in v.items()} for y, v in q["y"].items()}
          for q in td["phan_2"]]
    p3 = [[{s: do(f"p3_{q['cau']}_{j}_{s}", xy) for s, xy in col.items()} for j, col in enumerate(q["cot"])]
          for q in td["phan_3"]]

    t = _nguong([v[2] for v in diem.values()])
    mo_ho = (t - 0.12, t + 0.05)                   # vùng "không chắc chắn"
    canh_bao = []

    def chon(nhom, ten):
        """Trả về danh sách lựa chọn đã tô trong 1 nhóm."""
        da_to = [k for k, v in nhom.items() if v >= t]
        ro = any(v >= t + 0.15 for v in nhom.values())
        sat_nguong = any(t - 0.05 <= v < t + 0.05 for v in nhom.values())
        mo = any(mo_ho[0] <= v < t for v in nhom.values())
        if sat_nguong or (mo and not ro):
            canh_bao.append(f"{ten}: tô mờ/chưa rõ")
        return da_to

    def mot_so(cols, ten):
        s = ""
        for j, col in enumerate(cols):
            c = chon(col, f"{ten} cột {j + 1}")
            s += c[0] if len(c) == 1 else ("?" if not c else "*")
        if "?" in s or "*" in s:
            canh_bao.append(f"{ten} đọc không hợp lệ ({s})")
        return s

    kq = {"so_bao_danh": mot_so(sbd, "SBD"), "ma_de": mot_so(made, "Mã đề")}

    kq["phan_1"] = []
    for i, nhom in enumerate(p1):
        c = chon(nhom, f"I.{i + 1}")
        kq["phan_1"].append(c[0] if len(c) == 1 else ("" if not c else "X"))

    kq["phan_2"] = []
    for i, cau in enumerate(p2):
        y_kq = {}
        for y, nhom in cau.items():
            c = chon(nhom, f"II.{i + 1}{y}")
            y_kq[y] = {"D": "Đ", "S": "S"}[c[0]] if len(c) == 1 else ("" if not c else "X")
        kq["phan_2"].append(y_kq)

    kq["phan_3"] = []
    for i, cols in enumerate(p3):
        s, hop_le = "", True
        for j, col in enumerate(cols):
            c = chon(col, f"III.{i + 1} cột {j + 1}")
            if len(c) == 1:
                s += c[0]
            elif len(c) > 1:
                hop_le = False
        kq["phan_3"].append(s if hop_le else "X")

    kq["nguong"] = round(t, 3)
    kq["canh_bao"] = canh_bao
    kq["_anh_nan"] = warped
    kq["_diem"] = diem
    return kq


def ve_ket_qua(kq, mau_o=None):
    """Ảnh minh họa: khoanh các ô đã đọc là tô (xanh) / không chắc (cam)."""
    img = cv2.cvtColor(kq["_anh_nan"], cv2.COLOR_GRAY2BGR)
    t = kq["nguong"]
    for key, (x, y, v) in kq["_diem"].items():
        c = (int(x * PX), int(y * PX))
        if mau_o and key in mau_o:
            cv2.circle(img, c, 26, mau_o[key], 4)
        elif v >= t:
            cv2.circle(img, c, 26, (0, 170, 0), 4)
        elif v >= t - 0.12:
            cv2.circle(img, c, 26, (0, 140, 255), 4)
    return img


if __name__ == "__main__":
    import sys
    kq = doc_phieu(cv2.imread(sys.argv[1]))
    print({k: v for k, v in kq.items() if not k.startswith("_")})
