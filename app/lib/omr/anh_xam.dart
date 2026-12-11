import 'dart:math' as math;
import 'dart:typed_data';

/// Ảnh xám 8 bit đơn giản (pure Dart) dùng cho xử lý phiếu.
class AnhXam {
  final int w, h;
  final Uint8List px;
  AnhXam(this.w, this.h, this.px);
  factory AnhXam.moi(int w, int h, [int nen = 0]) {
    final p = Uint8List(w * h);
    if (nen != 0) p.fillRange(0, p.length, nen);
    return AnhXam(w, h, p);
  }

  int at(int x, int y) => px[y * w + x];

  /// Lấy mẫu song tuyến; ngoài ảnh trả về 255 (giấy trắng).
  double mau(double x, double y) {
    if (x < 0 || y < 0 || x > w - 1 || y > h - 1) return 255;
    final x0 = x.floor(), y0 = y.floor();
    final x1 = x0 + 1 < w ? x0 + 1 : x0, y1 = y0 + 1 < h ? y0 + 1 : y0;
    final fx = x - x0, fy = y - y0;
    final a = px[y0 * w + x0], b = px[y0 * w + x1];
    final c = px[y1 * w + x0], d = px[y1 * w + x1];
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy;
  }

  /// Thu nhỏ bằng trung bình vùng sao cho cạnh dài <= [canhMax].
  AnhXam thuNho(int canhMax) {
    final dai = math.max(w, h);
    if (dai <= canhMax) return this;
    final s = dai / canhMax;
    final nw = (w / s).floor(), nh = (h / s).floor();
    final out = Uint8List(nw * nh);
    for (var y = 0; y < nh; y++) {
      final sy0 = (y * s).floor(), sy1 = math.min(h, ((y + 1) * s).floor());
      for (var x = 0; x < nw; x++) {
        final sx0 = (x * s).floor(), sx1 = math.min(w, ((x + 1) * s).floor());
        var tong = 0, dem = 0;
        for (var yy = sy0; yy < sy1; yy++) {
          final r = yy * w;
          for (var xx = sx0; xx < sx1; xx++) {
            tong += px[r + xx];
            dem++;
          }
        }
        out[y * nw + x] = dem == 0 ? 255 : tong ~/ dem;
      }
    }
    return AnhXam(nw, nh, out);
  }

  /// Ảnh tích phân (dùng cho làm mờ và ngưỡng thích nghi).
  Float64List tichPhan() {
    final ii = Float64List((w + 1) * (h + 1));
    for (var y = 0; y < h; y++) {
      var hang = 0.0;
      for (var x = 0; x < w; x++) {
        hang += px[y * w + x];
        ii[(y + 1) * (w + 1) + x + 1] = ii[y * (w + 1) + x + 1] + hang;
      }
    }
    return ii;
  }

  static double tongVung(Float64List ii, int w, int x0, int y0, int x1, int y1) {
    // tổng trên [x0, x1) x [y0, y1)
    final W = w + 1;
    return ii[y1 * W + x1] - ii[y0 * W + x1] - ii[y1 * W + x0] + ii[y0 * W + x0];
  }

  AnhXam lamMo(int r) {
    final ii = tichPhan();
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - r), y1 = math.min(h, y + r + 1);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - r), x1 = math.min(w, x + r + 1);
        out[y * w + x] = (tongVung(ii, w, x0, y0, x1, y1) / ((x1 - x0) * (y1 - y0))).round();
      }
    }
    return AnhXam(w, h, out);
  }

  /// Ngưỡng thích nghi theo trung bình cục bộ: 1 = vùng tối (mực), 0 = nền.
  Uint8List nguongThichNghi(int khoi, double c) {
    final ii = tichPhan();
    final r = khoi ~/ 2;
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - r), y1 = math.min(h, y + r + 1);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - r), x1 = math.min(w, x + r + 1);
        final tb = tongVung(ii, w, x0, y0, x1, y1) / ((x1 - x0) * (y1 - y0));
        out[y * w + x] = px[y * w + x] < tb - c ? 1 : 0;
      }
    }
    return out;
  }

  /// Xoay ảnh 90° theo chiều kim đồng hồ [lan] lần.
  AnhXam xoay90(int lan) {
    lan %= 4;
    if (lan == 0) return this;
    var a = this;
    for (var k = 0; k < lan; k++) {
      final out = Uint8List(a.w * a.h);
      final nw = a.h, nh = a.w;
      for (var y = 0; y < a.h; y++) {
        for (var x = 0; x < a.w; x++) {
          out[x * nw + (nw - 1 - y)] = a.px[y * a.w + x];
        }
      }
      a = AnhXam(nw, nh, out);
    }
    return a;
  }
}

/// Ngưỡng Otsu trên dãy giá trị 0..255.
int otsu(List<int> hist) {
  var tong = 0, sum = 0.0;
  for (var i = 0; i < 256; i++) {
    tong += hist[i];
    sum += i * hist[i];
  }
  var sumB = 0.0, wB = 0, best = 0.0, t = 0;
  for (var i = 0; i < 256; i++) {
    wB += hist[i];
    if (wB == 0) continue;
    final wF = tong - wB;
    if (wF == 0) break;
    sumB += i * hist[i];
    final mB = sumB / wB, mF = (sum - sumB) / wF;
    final v = wB * wF * (mB - mF) * (mB - mF);
    if (v > best) {
      best = v;
      t = i;
    }
  }
  return t;
}
