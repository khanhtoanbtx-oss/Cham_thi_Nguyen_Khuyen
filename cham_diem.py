"""
Chấm điểm hàng loạt ảnh phiếu và xuất Excel.

Tạo file đáp án mẫu (rồi điền đáp án vào Excel):
    python3 cham_diem.py --tao-mau --mon Toan --so-ma-de 4

Chấm cả thư mục ảnh:
    python3 cham_diem.py --mon Toan --dap-an dap_an_Toan.xlsx --anh thu_muc_anh --ra ket_qua.xlsx

Định dạng đáp án (sheet "Đáp án"): mỗi hàng một mã đề.
  - Cột "I.1"... : A/B/C/D
  - Cột "II.1"...: 4 kí tự cho ý a,b,c,d, ví dụ "ĐSĐS" (chấp nhận D thay cho Đ)
  - Cột "III.1"..: đáp số, ví dụ "-1,5" hoặc "12"
"""
import argparse
import glob
import json
import os
import sys

import cv2
from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

from doc_phieu import LoiDocPhieu, doc_phieu, nap_toa_do, ve_ket_qua

THU_MUC = os.path.dirname(os.path.abspath(__file__))
XANH, DO, VANG = (PatternFill("solid", fgColor=c) for c in ("C6EFCE", "FFC7CE", "FFEB9C"))
DAM = Font(bold=True)


def nap_mon(ma_mon):
    with open(os.path.join(THU_MUC, "mon_thi.json"), encoding="utf-8") as f:
        ds = json.load(f)
    if ma_mon not in ds:
        sys.exit(f"Không có môn '{ma_mon}'. Các môn: {', '.join(k for k in ds if not k.startswith('_'))}")
    return ds[ma_mon]


def cot_dap_an(mon):
    return ([f"I.{i}" for i in range(1, mon["phan_1"] + 1)] +
            [f"II.{i}" for i in range(1, mon["phan_2"] + 1)] +
            [f"III.{i}" for i in range(1, mon["phan_3"] + 1)])


def tao_mau(ma_mon, so_ma_de, ra):
    mon = nap_mon(ma_mon)
    wb = Workbook()
    ws = wb.active
    ws.title = "Đáp án"
    ws.append(["Mã đề"] + cot_dap_an(mon))
    for c in ws[1]:
        c.font = DAM
    for _ in range(so_ma_de):
        ws.append([""])
    ws.column_dimensions["A"].width = 10
    ghi = wb.create_sheet("Hướng dẫn")
    for dong in [f"Môn: {mon['ten']}",
                 "Mỗi hàng một mã đề (4 chữ số, ví dụ 0101). Định dạng ô Mã đề là Text để giữ số 0 ở đầu.",
                 "Phần I: A, B, C hoặc D.",
                 "Phần II: 4 kí tự cho ý a, b, c, d. Ví dụ ĐSĐS (có thể gõ D thay cho Đ).",
                 "Phần III: đáp số, ví dụ -1,5  hoặc  12  hoặc  0,25"]:
        ghi.append([dong])
    for row in ws.iter_rows(min_row=2, max_row=so_ma_de + 1, max_col=1):
        row[0].number_format = "@"
    wb.save(ra)
    print(f"Đã tạo {ra}")


def nap_dap_an(duong_dan, mon):
    ws = load_workbook(duong_dan, data_only=True)["Đáp án"]
    tieu_de = [str(c.value).strip() if c.value is not None else "" for c in ws[1]]
    can = cot_dap_an(mon)
    thieu = [c for c in can if c not in tieu_de]
    if thieu:
        sys.exit(f"File đáp án thiếu cột: {', '.join(thieu)}")
    dap_an = {}
    for row in ws.iter_rows(min_row=2, values_only=True):
        if row[0] is None or str(row[0]).strip() == "":
            continue
        ma = str(row[0]).strip().split(".")[0].zfill(4)
        g = {tieu_de[i]: ("" if v is None else str(v).strip()) for i, v in enumerate(row)}
        dap_an[ma] = {
            "p1": [g[f"I.{i}"].upper() for i in range(1, mon["phan_1"] + 1)],
            "p2": [g[f"II.{i}"].upper().replace("D", "Đ") for i in range(1, mon["phan_2"] + 1)],
            "p3": [g[f"III.{i}"] for i in range(1, mon["phan_3"] + 1)],
        }
    return dap_an


def bang_nhau_p3(hs, da):
    a, b = hs.replace(".", ","), da.replace(".", ",").replace(" ", "")
    if not a or a == "X":
        return False
    if a == b:
        return True
    try:
        return abs(float(a.replace(",", ".")) - float(b.replace(",", "."))) < 1e-9
    except ValueError:
        return False


def cham(kq, mon, da):
    """Trả về điểm từng phần, chi tiết đúng/sai và màu khoanh trên ảnh kiểm tra."""
    d1 = d2 = d3 = 0.0
    chi_tiet, mau = [], {}
    G, R, B = (0, 170, 0), (0, 0, 230), (230, 120, 0)   # đúng / sai / đáp án đúng bị bỏ sót
    for i in range(mon["phan_1"]):
        hs, dung = kq["phan_1"][i], da["p1"][i]
        ok = hs == dung
        d1 += mon["diem_p1"] if ok else 0
        chi_tiet.append((f"I.{i + 1}", hs, ok))
        if hs in "ABCD" and hs:
            mau[f"p1_{i + 1}_{hs}"] = G if ok else R
        if not ok and dung in ("A", "B", "C", "D"):
            mau[f"p1_{i + 1}_{dung}"] = B
    for i in range(mon["phan_2"]):
        y_hs, dung = kq["phan_2"][i], da["p2"][i]
        so_dung, s = 0, ""
        for j, y in enumerate("abcd"):
            hs = y_hs[y]
            s += hs or "_"
            ok = j < len(dung) and hs == dung[j]
            so_dung += ok
            if hs in ("Đ", "S"):
                mau[f"p2_{i + 1}{y}_{'D' if hs == 'Đ' else 'S'}"] = G if ok else R
            if not ok and j < len(dung):
                mau[f"p2_{i + 1}{y}_{'D' if dung[j] == 'Đ' else 'S'}"] = B
        diem = mon["diem_p2"][so_dung - 1] if so_dung else 0
        d2 += diem
        chi_tiet.append((f"II.{i + 1}", s, so_dung == 4))
    for i in range(mon["phan_3"]):
        hs, dung = kq["phan_3"][i], da["p3"][i]
        ok = bang_nhau_p3(hs, dung)
        d3 += mon["diem_p3"] if ok else 0
        chi_tiet.append((f"III.{i + 1}", hs, ok))
        for key, (_, _, v) in kq["_diem"].items():
            if key.startswith(f"p3_{i + 1}_") and v >= kq["nguong"]:
                mau[key] = G if ok else R
    return round(d1, 2), round(d2, 2), round(d3, 2), chi_tiet, mau


def kiem_tra_cau_thua(kq, mon):
    """Thí sinh tô vào câu không thuộc đề môn này."""
    thua = [f"I.{i + 1}" for i in range(mon["phan_1"], len(kq["phan_1"])) if kq["phan_1"][i]]
    thua += [f"II.{i + 1}" for i in range(mon["phan_2"], len(kq["phan_2"])) if any(kq["phan_2"][i].values())]
    thua += [f"III.{i + 1}" for i in range(mon["phan_3"], len(kq["phan_3"])) if kq["phan_3"][i]]
    return thua


def main():
    ap = argparse.ArgumentParser(description="Chấm phiếu trả lời trắc nghiệm mẫu TN2025-DC")
    ap.add_argument("--mon", required=True, help="Mã môn trong mon_thi.json, ví dụ Toan, Vat_li, Ngoai_ngu")
    ap.add_argument("--tao-mau", action="store_true", help="Chỉ tạo file Excel đáp án mẫu")
    ap.add_argument("--so-ma-de", type=int, default=4)
    ap.add_argument("--dap-an", help="File Excel đáp án")
    ap.add_argument("--anh", help="Thư mục ảnh phiếu (jpg/png)")
    ap.add_argument("--ra", default="ket_qua.xlsx")
    ap.add_argument("--anh-kiem-tra", default="anh_kiem_tra", help="Thư mục lưu ảnh đã khoanh để giáo viên xem lại")
    a = ap.parse_args()

    if a.tao_mau:
        tao_mau(a.mon, a.so_ma_de, a.ra if a.ra != "ket_qua.xlsx" else f"dap_an_{a.mon}.xlsx")
        return
    if not (a.dap_an and a.anh):
        ap.error("Cần --dap-an và --anh")

    mon = nap_mon(a.mon)
    dap_an = nap_dap_an(a.dap_an, mon)
    td = nap_toa_do()
    os.makedirs(a.anh_kiem_tra, exist_ok=True)
    anh = sorted(p for p in glob.glob(os.path.join(a.anh, "*"))
                 if p.lower().endswith((".jpg", ".jpeg", ".png", ".bmp", ".webp")))
    if not anh:
        sys.exit("Không có ảnh nào trong thư mục")

    wb = Workbook()
    ws = wb.active
    ws.title = "Kết quả"
    ws.append(["STT", "Ảnh", "Số báo danh", "Mã đề", "Phần I", "Phần II", "Phần III", "Tổng điểm",
               "Cần xem lại", "Ghi chú"])
    wc = wb.create_sheet("Chi tiết")
    wc.append(["Ảnh", "Số báo danh", "Mã đề"] + cot_dap_an(mon))
    for w in (ws, wc):
        for c in w[1]:
            c.font = DAM

    for stt, p in enumerate(anh, 1):
        ten = os.path.basename(p)
        img = cv2.imread(p)
        try:
            if img is None:
                raise LoiDocPhieu("Không mở được ảnh")
            kq = doc_phieu(img, td)
        except LoiDocPhieu as e:
            ws.append([stt, ten, "", "", "", "", "", "", "CÓ", f"Lỗi: {e}"])
            for c in ws[ws.max_row]:
                c.fill = DO
            print(f"[{stt}/{len(anh)}] {ten}: LỖI – {e}")
            continue

        ghi_chu = list(kq["canh_bao"])
        thua = kiem_tra_cau_thua(kq, mon)
        if thua:
            ghi_chu.append("Tô vào câu ngoài đề: " + ", ".join(thua))
        da = dap_an.get(kq["ma_de"])
        if da is None:
            ghi_chu.insert(0, f"Không có đáp án cho mã đề {kq['ma_de']}")
            ws.append([stt, ten, kq["so_bao_danh"], kq["ma_de"], "", "", "", "", "CÓ", "; ".join(ghi_chu)])
            for c in ws[ws.max_row]:
                c.fill = DO
            cv2.imwrite(os.path.join(a.anh_kiem_tra, os.path.splitext(ten)[0] + "_kt.jpg"), ve_ket_qua(kq))
            print(f"[{stt}/{len(anh)}] {ten}: không có đáp án mã đề {kq['ma_de']}")
            continue

        d1, d2, d3, chi_tiet, mau = cham(kq, mon, da)
        tong = round(d1 + d2 + d3, 2)
        xem_lai = "CÓ" if kq["canh_bao"] or "?" in kq["so_bao_danh"] + kq["ma_de"] else ""
        ws.append([stt, ten, kq["so_bao_danh"], kq["ma_de"], d1, d2, d3, tong, xem_lai, "; ".join(ghi_chu)])
        if xem_lai:
            for c in ws[ws.max_row]:
                c.fill = VANG
        wc.append([ten, kq["so_bao_danh"], kq["ma_de"]] + [hs for _, hs, _ in chi_tiet])
        for k, (_, _, ok) in enumerate(chi_tiet):
            wc.cell(wc.max_row, 4 + k).fill = XANH if ok else DO
        cv2.imwrite(os.path.join(a.anh_kiem_tra, os.path.splitext(ten)[0] + "_kt.jpg"),
                    ve_ket_qua(kq, mau), [cv2.IMWRITE_JPEG_QUALITY, 80])
        print(f"[{stt}/{len(anh)}] {ten}: SBD {kq['so_bao_danh']} – mã đề {kq['ma_de']} – {tong} điểm"
              + (" (cần xem lại)" if xem_lai else ""))

    for w, rong in ((ws, [5, 22, 13, 8, 8, 8, 9, 10, 11, 60]), (wc, [22, 13, 8])):
        for i, r in enumerate(rong, 1):
            w.column_dimensions[get_column_letter(i)].width = r
        w.freeze_panes = "A2"
    for row in wc.iter_rows(min_row=1):
        for c in row[3:]:
            c.alignment = Alignment(horizontal="center")
    wb.save(a.ra)
    print(f"\nĐã lưu {a.ra} và ảnh kiểm tra trong thư mục {a.anh_kiem_tra}/")


if __name__ == "__main__":
    main()
