/// Đọc ảnh chụp phiếu trả lời (mẫu TN2025-DC) – bản Dart của doc_phieu.py.
///
///  1. Tìm 4 ô vuông đen ở góc (ảnh thu nhỏ) -> phép biến đổi phối cảnh mm -> ảnh.
///  2. Thử 4 hướng xoay, chọn hướng có dấu định hướng đen (chụp ngược/ngang đều đọc được).
///  3. Tinh chỉnh bằng 2 ô vuông phụ giữa mép (chống co giãn khi photo).
///  4. Nắn ảnh để hiển thị, ước lượng nền giấy để khử bóng/sáng không đều.
///  5. Đo độ đen từng ô, ngưỡng tự động theo từng phiếu, giải mã SBD, mã đề, phần I–III.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'anh_xam.dart';
import 'hinh_hoc.dart';
import 'mau_phieu.dart';

const double pxHien = 5; // px/mm của ảnh nắn để hiển thị
const double _pxDo = 8; // mật độ lấy mẫu khi đo ô tô

class LoiDocPhieu implements Exception {
  final String thongBao;
  LoiDocPhieu(this.thongBao);
  @override
  String toString() => thongBao;
}

class ODo {
  final double x, y, v; // mm, độ đen 0..1
  const ODo(this.x, this.y, this.v);
}

class KetQuaDoc {
  String soBaoDanh, maDe;
  final List<String> phan1; // 'A'..'D', '' trống, 'X' tô nhiều
  final List<Map<String, String>> phan2; // {a..d: 'Đ' | 'S' | '' | 'X'}
  final List<String> phan3; // chuỗi đáp số, 'X' nếu một cột tô nhiều
  final double nguong;
  final List<String> canhBao;
  final Map<String, ODo> diem;
  final AnhXam anhNan;
  KetQuaDoc(this.soBaoDanh, this.maDe, this.phan1, this.phan2, this.phan3, this.nguong, this.canhBao,
      this.diem, this.anhNan);
}

// ------------------------------------------------------------------ tìm marker
class UngVien {
  final double x, y, dienTich;
  UngVien(this.x, this.y, this.dienTich);
}

/// Các vùng gần vuông, tô đặc màu đen, tối hơn hẳn xung quanh.
List<UngVien> timUngVienMarker(AnhXam g) {
  final w = g.w, h = g.h;
  final dai = math.max(w, h);
  final mo = g.lamMo(2);
  final bw = mo.nguongThichNghi((dai / 25).floor() | 1, 15);
  final minA = math.pow(dai / 297 * 2.5, 2).toDouble();
  final maxA = w * h * 0.01;
  final nhan = Int32List(w * h);
  final stack = Int32List(w * h);
  final out = <UngVien>[];
  var soNhan = 0;
  for (var i0 = 0; i0 < w * h; i0++) {
    if (bw[i0] == 0 || nhan[i0] != 0) continue;
    soNhan++;
    var sp = 0, dt = 0, sx = 0.0, sy = 0.0, sg = 0.0;
    var x0 = w, y0 = h, x1 = 0, y1 = 0;
    stack[sp++] = i0;
    nhan[i0] = soNhan;
    while (sp > 0) {
      final i = stack[--sp];
      final x = i % w, y = i ~/ w;
      dt++;
      sx += x;
      sy += y;
      sg += g.px[i];
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
      if (x > 0 && bw[i - 1] == 1 && nhan[i - 1] == 0) {
        nhan[i - 1] = soNhan;
        stack[sp++] = i - 1;
      }
      if (x < w - 1 && bw[i + 1] == 1 && nhan[i + 1] == 0) {
        nhan[i + 1] = soNhan;
        stack[sp++] = i + 1;
      }
      if (y > 0 && bw[i - w] == 1 && nhan[i - w] == 0) {
        nhan[i - w] = soNhan;
        stack[sp++] = i - w;
      }
      if (y < h - 1 && bw[i + w] == 1 && nhan[i + w] == 0) {
        nhan[i + w] = soNhan;
        stack[sp++] = i + w;
      }
    }
    if (dt < minA || dt > maxA) continue;
    final bwW = x1 - x0 + 1, bwH = y1 - y0 + 1;
    if (math.max(bwW, bwH) / math.min(bwW, bwH) > 1.6) continue;
    final cx = sx / dt, cy = sy / dt;
    // hình vuông đặc: (khoảng cách xa nhất tới tâm)^2 / diện tích ≈ 0.5 (hình tròn ≈ 0.32)
    var maxD = 0.0;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        if (nhan[y * w + x] != soNhan) continue;
        final d = (x - cx) * (x - cx) + (y - cy) * (y - cy);
        if (d > maxD) maxD = d;
      }
    }
    final tiLe = math.pow(math.sqrt(maxD) + 0.5, 2) / dt; // +0.5 px bù rời rạc hóa (ảnh nhỏ)
    if (tiLe < 0.38 || tiLe > 0.65) continue;
    // phải tối hơn rõ rệt so với viền xung quanh
    final le = (math.max(bwW, bwH) * 0.4).ceil();
    var sn = 0.0, dn = 0;
    final ax0 = math.max(0, x0 - le), ax1 = math.min(w - 1, x1 + le);
    final ay0 = math.max(0, y0 - le), ay1 = math.min(h - 1, y1 + le);
    for (var x = ax0; x <= ax1; x++) {
      sn += g.px[ay0 * w + x] + g.px[ay1 * w + x];
      dn += 2;
    }
    for (var y = ay0; y <= ay1; y++) {
      sn += g.px[y * w + ax0] + g.px[y * w + ax1];
      dn += 2;
    }
    if (sg / dt > 0.62 * (sn / dn)) continue;
    out.add(UngVien(cx, cy, dt.toDouble()));
  }
  return out;
}

/// Chọn 4 marker góc: các ô lớn nhất, xếp theo trên-trái, trên-phải, dưới-phải, dưới-trái (trong ảnh).
List<Diem>? chon4Goc(List<UngVien> c) {
  if (c.length < 4) return null;
  final dts = c.map((e) => e.dienTich).toList()..sort((a, b) => b.compareTo(a));
  final p = c.where((e) => e.dienTich >= dts[3] * 0.6).map((e) => Diem(e.x, e.y)).toList();
  Diem chon(double Function(Diem) f, bool lonNhat) =>
      p.reduce((a, b) => (lonNhat ? f(a) >= f(b) : f(a) <= f(b)) ? a : b);
  final tl = chon((d) => d.x + d.y, false), br = chon((d) => d.x + d.y, true);
  final tr = chon((d) => d.x - d.y, true), bl = chon((d) => d.x - d.y, false);
  final q = [tl, tr, br, bl];
  for (var i = 0; i < 4; i++) {
    for (var j = i + 1; j < 4; j++) {
      if (q[i].kc(q[j]) < 1) return null;
    }
  }
  return q;
}

/// Dò nhanh 4 góc trên khung hình camera (ảnh nhỏ). Trả về null nếu chưa thấy.
List<Diem>? timGocNhanh(AnhXam nho) => chon4Goc(timUngVienMarker(nho));

// ------------------------------------------------------------------ đọc phiếu
double _tbVung(AnhXam g, MaTran3 H, Diem tam, double nuaCanh) {
  var s = 0.0, n = 0;
  for (var dy = -nuaCanh; dy <= nuaCanh; dy += 0.25) {
    for (var dx = -nuaCanh; dx <= nuaCanh; dx += 0.25) {
      final p = H.bien(Diem(tam.x + dx, tam.y + dy));
      s += g.mau(p.x, p.y);
      n++;
    }
  }
  return s / n;
}

Diem? _timMarkerPhu(AnhXam g, MaTran3 H, Diem p) {
  const nua = 5.0; // mm
  final n = (2 * nua * _pxDo).round();
  final roi = AnhXam.moi(n, n);
  final hist = List<int>.filled(256, 0);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final q = H.bien(Diem(p.x - nua + (x + 0.5) / _pxDo, p.y - nua + (y + 0.5) / _pxDo));
      final v = g.mau(q.x, q.y).round().clamp(0, 255);
      roi.px[y * n + x] = v;
      hist[v]++;
    }
  }
  final t = otsu(hist);
  // thành phần tối lớn nhất
  final nhan = Int32List(n * n);
  var best = 0, bx = 0.0, by = 0.0, so = 0;
  final st = <int>[];
  for (var i0 = 0; i0 < n * n; i0++) {
    if (roi.px[i0] > t || nhan[i0] != 0) continue;
    so++;
    var dt = 0, sx = 0.0, sy = 0.0;
    st.add(i0);
    nhan[i0] = so;
    while (st.isNotEmpty) {
      final i = st.removeLast();
      final x = i % n, y = i ~/ n;
      dt++;
      sx += x;
      sy += y;
      for (final j in [if (x > 0) i - 1, if (x < n - 1) i + 1, if (y > 0) i - n, if (y < n - 1) i + n]) {
        if (roi.px[j] <= t && nhan[j] == 0) {
          nhan[j] = so;
          st.add(j);
        }
      }
    }
    if (dt > best) {
      best = dt;
      bx = sx / dt;
      by = sy / dt;
    }
  }
  final dtMm = best / (_pxDo * _pxDo);
  if (dtMm < 6 || dtMm > 36) return null; // marker phụ 4x4 mm = 16 mm²
  final c = Diem(p.x - nua + (bx + 0.5) / _pxDo, p.y - nua + (by + 0.5) / _pxDo);
  return c.kc(p) < 4 ? c : null;
}

double _nguong(List<double> s) {
  final hist = List<int>.filled(256, 0);
  for (final v in s) {
    hist[(v * 255).round().clamp(0, 255)]++;
  }
  var t = otsu(hist) / 255.0;
  final ro = s.where((v) => v >= 0.5).toList()..sort();
  if (ro.length >= 5) t = math.max(t, 0.45 * ro[ro.length ~/ 2]);
  return t.clamp(0.30, 0.55);
}

/// Đọc một ảnh phiếu (ảnh xám, độ phân giải bất kỳ).
KetQuaDoc docPhieu(AnhXam goc, MauPhieu mau) {
  final g = goc.thuNho(2400);
  final nho = g.thuNho(1600);
  final s = g.w / nho.w;
  final q = chon4Goc(timUngVienMarker(nho));
  if (q == null) throw LoiDocPhieu('Không tìm thấy đủ 4 ô vuông định vị ở góc phiếu');
  final quad = [for (final d in q) Diem((d.x + 0.5) * s - 0.5, (d.y + 0.5) * s - 0.5)];

  // --- thử 4 hướng, chọn hướng có dấu định hướng đen nhất
  MaTran3? H;
  var tot = double.infinity;
  final thamChieu = Diem(mau.dauDinhHuong.x + 11, mau.dauDinhHuong.y);
  for (var k = 0; k < 4; k++) {
    final anh = [for (var i = 0; i < 4; i++) quad[(i + k) % 4]];
    final hk = timPhoiCanh(mau.marker, anh);
    final r = _tbVung(g, hk, mau.dauDinhHuong, 0.8) / math.max(_tbVung(g, hk, thamChieu, 0.8), 1);
    if (r < tot) {
      tot = r;
      H = hk;
    }
  }
  if (H == null || tot > 0.6) {
    throw LoiDocPhieu('Không thấy dấu định hướng – có thể không phải mẫu phiếu này');
  }

  // --- tinh chỉnh bằng marker phụ giữa mép
  final mm = [...mau.marker], anhP = [for (final p in mau.marker) H.bien(p)];
  for (final p in mau.markerPhu.values) {
    final c = _timMarkerPhu(g, H, p);
    if (c != null) {
      mm.add(p);
      anhP.add(H.bien(c));
    }
  }
  if (mm.length > 4) H = timPhoiCanh(mm, anhP);
  final hf = H;

  // --- ảnh nắn để hiển thị + bản đồ nền giấy
  final rongPx = (mau.rong * pxHien).round(), caoPx = (mau.cao * pxHien).round();
  final nan = AnhXam.moi(rongPx, caoPx);
  final m = hf.m;
  for (var y = 0; y < caoPx; y++) {
    final my = (y + 0.5) / pxHien;
    for (var x = 0; x < rongPx; x++) {
      final mx = (x + 0.5) / pxHien;
      final d = m[6] * mx + m[7] * my + m[8];
      nan.px[y * rongPx + x] =
          g.mau((m[0] * mx + m[1] * my + m[2]) / d, (m[3] * mx + m[4] * my + m[5]) / d).round();
    }
  }
  final nen = _BanDoNen(nan, pxHien);

  // --- đo độ đen từng ô
  final r = mau.banKinh * 0.72;
  final mauO = <Diem>[];
  for (var dy = -r; dy <= r; dy += 1 / _pxDo) {
    for (var dx = -r; dx <= r; dx += 1 / _pxDo) {
      if (dx * dx + dy * dy <= r * r) mauO.add(Diem(dx, dy));
    }
  }
  final diem = <String, ODo>{};
  double doO(String key, Diem p) {
    var sum = 0.0;
    for (final o in mauO) {
      final a = hf.bien(Diem(p.x + o.x, p.y + o.y));
      sum += g.mau(a.x, a.y);
    }
    final v = (1 - sum / mauO.length / nen.tai(p.x, p.y)).clamp(0.0, 1.0);
    diem[key] = ODo(p.x, p.y, v);
    return v;
  }

  final sbd = [
    for (var j = 0; j < mau.soBaoDanh.length; j++)
      mau.soBaoDanh[j].map((d, p) => MapEntry(d, doO('sbd${j}_$d', p)))
  ];
  final made = [
    for (var j = 0; j < mau.maDe.length; j++) mau.maDe[j].map((d, p) => MapEntry(d, doO('md${j}_$d', p)))
  ];
  final p1 = [
    for (var i = 0; i < mau.phan1.length; i++)
      mau.phan1[i].map((ch, p) => MapEntry(ch, doO('p1_${i + 1}_$ch', p)))
  ];
  final p2 = [
    for (var i = 0; i < mau.phan2.length; i++)
      mau.phan2[i].map((y, v) => MapEntry(y, v.map((k, p) => MapEntry(k, doO('p2_${i + 1}${y}_$k', p)))))
  ];
  final p3 = [
    for (var i = 0; i < mau.phan3.length; i++)
      [
        for (var j = 0; j < mau.phan3[i].length; j++)
          mau.phan3[i][j].map((sym, p) => MapEntry(sym, doO('p3_${i + 1}_${j}_$sym', p)))
      ]
  ];

  final t = _nguong(diem.values.map((e) => e.v).toList());
  final canhBao = <String>[];
  List<String> chon(Map<String, double> nhom, String ten) {
    final daTo = [for (final e in nhom.entries) if (e.value >= t) e.key];
    final ro = nhom.values.any((v) => v >= t + 0.15);
    final satNguong = nhom.values.any((v) => v >= t - 0.05 && v < t + 0.05);
    final mo = nhom.values.any((v) => v >= t - 0.12 && v < t);
    if (satNguong || (mo && !ro)) canhBao.add('$ten: tô mờ/chưa rõ');
    return daTo;
  }

  String motSo(List<Map<String, double>> cols, String ten) {
    final b = StringBuffer();
    for (var j = 0; j < cols.length; j++) {
      final c = chon(cols[j], '$ten cột ${j + 1}');
      b.write(c.length == 1 ? c[0] : (c.isEmpty ? '?' : '*'));
    }
    final s = b.toString();
    if (s.contains('?') || s.contains('*')) canhBao.add('$ten đọc không hợp lệ ($s)');
    return s;
  }

  final soBD = motSo(sbd, 'SBD');
  final maDe = motSo(made, 'Mã đề');
  final kq1 = <String>[];
  for (var i = 0; i < p1.length; i++) {
    final c = chon(p1[i], 'I.${i + 1}');
    kq1.add(c.length == 1 ? c[0] : (c.isEmpty ? '' : 'X'));
  }
  final kq2 = <Map<String, String>>[];
  for (var i = 0; i < p2.length; i++) {
    final yk = <String, String>{};
    p2[i].forEach((y, nhom) {
      final c = chon(nhom, 'II.${i + 1}$y');
      yk[y] = c.length == 1 ? (c[0] == 'D' ? 'Đ' : 'S') : (c.isEmpty ? '' : 'X');
    });
    kq2.add(yk);
  }
  final kq3 = <String>[];
  for (var i = 0; i < p3.length; i++) {
    final b = StringBuffer();
    var hopLe = true;
    for (var j = 0; j < p3[i].length; j++) {
      final c = chon(p3[i][j], 'III.${i + 1} cột ${j + 1}');
      if (c.length == 1) {
        b.write(c[0]);
      } else if (c.length > 1) {
        hopLe = false;
      }
    }
    kq3.add(hopLe ? b.toString() : 'X');
  }
  return KetQuaDoc(soBD, maDe, kq1, kq2, kq3, t, canhBao, diem, nan);
}

/// Độ sáng nền giấy theo từng khối 6 mm (phân vị 95%), nội suy song tuyến.
class _BanDoNen {
  late final int gw, gh;
  late final Float64List v;
  final double khoiMm = 6;
  _BanDoNen(AnhXam a, double px) {
    final k = (khoiMm * px).round();
    gw = (a.w / k).ceil();
    gh = (a.h / k).ceil();
    final tho = Float64List(gw * gh);
    for (var by = 0; by < gh; by++) {
      for (var bx = 0; bx < gw; bx++) {
        final hist = List<int>.filled(256, 0);
        var n = 0;
        for (var y = by * k; y < math.min(a.h, (by + 1) * k); y++) {
          for (var x = bx * k; x < math.min(a.w, (bx + 1) * k); x++) {
            hist[a.px[y * a.w + x]]++;
            n++;
          }
        }
        var dem = 0, p = 255;
        for (var i = 255; i >= 0; i--) {
          dem += hist[i];
          if (dem >= n * 0.05) {
            p = i;
            break;
          }
        }
        tho[by * gw + bx] = p.toDouble();
      }
    }
    v = Float64List(gw * gh);
    for (var y = 0; y < gh; y++) {
      for (var x = 0; x < gw; x++) {
        var mx = 0.0;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final xx = x + dx, yy = y + dy;
            if (xx >= 0 && yy >= 0 && xx < gw && yy < gh) mx = math.max(mx, tho[yy * gw + xx]);
          }
        }
        v[y * gw + x] = math.max(mx, 1);
      }
    }
  }

  double tai(double xMm, double yMm) {
    final fx = (xMm / khoiMm - 0.5).clamp(0, gw - 1.0), fy = (yMm / khoiMm - 0.5).clamp(0, gh - 1.0);
    final x0 = fx.floor(), y0 = fy.floor();
    final x1 = math.min(x0 + 1, gw - 1), y1 = math.min(y0 + 1, gh - 1);
    final ax = fx - x0, ay = fy - y0;
    return (v[y0 * gw + x0] * (1 - ax) + v[y0 * gw + x1] * ax) * (1 - ay) +
        (v[y1 * gw + x0] * (1 - ax) + v[y1 * gw + x1] * ax) * ay;
  }
}

/// Tọa độ (mm) của mọi ô theo khóa giống KetQuaDoc.diem – dùng để vẽ khoanh trên ảnh.
Map<String, Diem> toaDoO(MauPhieu m) => {
      for (var j = 0; j < m.soBaoDanh.length; j++)
        for (final e in m.soBaoDanh[j].entries) 'sbd${j}_${e.key}': e.value,
      for (var j = 0; j < m.maDe.length; j++)
        for (final e in m.maDe[j].entries) 'md${j}_${e.key}': e.value,
      for (var i = 0; i < m.phan1.length; i++)
        for (final e in m.phan1[i].entries) 'p1_${i + 1}_${e.key}': e.value,
      for (var i = 0; i < m.phan2.length; i++)
        for (final y in m.phan2[i].entries)
          for (final e in y.value.entries) 'p2_${i + 1}${y.key}_${e.key}': e.value,
      for (var i = 0; i < m.phan3.length; i++)
        for (var j = 0; j < m.phan3[i].length; j++)
          for (final e in m.phan3[i][j].entries) 'p3_${i + 1}_${j}_${e.key}': e.value,
    };
