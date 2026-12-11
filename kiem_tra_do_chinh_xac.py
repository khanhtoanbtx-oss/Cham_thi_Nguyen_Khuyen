"""So sánh kết quả đọc phiếu với đáp án thật của bộ ảnh giả lập."""
import json, sys, time, cv2
from doc_phieu import doc_phieu, nap_toa_do, LoiDocPhieu
from cham_diem import nap_mon
thu_muc = sys.argv[1] if len(sys.argv) > 1 else "anh_thu"
mon = nap_mon(sys.argv[2] if len(sys.argv) > 2 else "Toan")
that = json.load(open(f"{thu_muc}/dap_an_that.json", encoding="utf-8"))
td = nap_toa_do()
tong = sai = loi = 0; t0 = time.time()
for ten, g in that.items():
    try:
        kq = doc_phieu(cv2.imread(f"{thu_muc}/{ten}"), td)
    except LoiDocPhieu as e:
        print(ten, "LỖI:", e); loi += 1; continue
    doc = [kq["so_bao_danh"], kq["ma_de"]] + kq["phan_1"][:mon["phan_1"]] + \
          ["".join(y[k] or "_" for k in "abcd") for y in kq["phan_2"][:mon["phan_2"]]] + kq["phan_3"][:mon["phan_3"]]
    dung = [g["sbd"], g["ma_de"]] + g["p1"] + g["p2"] + g["p3"]
    sai_o = [(i, a, b) for i, (a, b) in enumerate(zip(doc, dung)) if a != b]
    tong += len(dung); sai += len(sai_o)
    if sai_o:
        print(ten, "sai:", sai_o, "ngưỡng", kq["nguong"], "cảnh báo:", kq["canh_bao"][:3])
print(f"\n{len(that)} phiếu, lỗi đọc {loi}, mục sai {sai}/{tong} ({100*(1-sai/max(tong,1)):.2f}% đúng), "
      f"{(time.time()-t0)/len(that):.2f} giây/phiếu")
