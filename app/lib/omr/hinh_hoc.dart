import 'dart:math' as math;

class Diem {
  final double x, y;
  const Diem(this.x, this.y);
  Diem operator +(Diem o) => Diem(x + o.x, y + o.y);
  Diem operator -(Diem o) => Diem(x - o.x, y - o.y);
  Diem operator *(double k) => Diem(x * k, y * k);
  double kc(Diem o) => math.sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y));
  @override
  String toString() => '(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// Ma trận đồng nhất 3x3 (biến đổi phối cảnh).
class MaTran3 {
  final List<double> m; // 9 phần tử, theo hàng
  MaTran3(this.m);

  Diem bien(Diem p) {
    final d = m[6] * p.x + m[7] * p.y + m[8];
    return Diem((m[0] * p.x + m[1] * p.y + m[2]) / d, (m[3] * p.x + m[4] * p.y + m[5]) / d);
  }

  MaTran3 operator *(MaTran3 o) {
    final r = List<double>.filled(9, 0);
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        var s = 0.0;
        for (var k = 0; k < 3; k++) {
          s += m[i * 3 + k] * o.m[k * 3 + j];
        }
        r[i * 3 + j] = s;
      }
    }
    return MaTran3(r);
  }

  MaTran3 nghichDao() {
    final a = m;
    final c00 = a[4] * a[8] - a[5] * a[7], c01 = a[5] * a[6] - a[3] * a[8], c02 = a[3] * a[7] - a[4] * a[6];
    final det = a[0] * c00 + a[1] * c01 + a[2] * c02;
    final id = 1 / det;
    return MaTran3([
      c00 * id, (a[2] * a[7] - a[1] * a[8]) * id, (a[1] * a[5] - a[2] * a[4]) * id,
      c01 * id, (a[0] * a[8] - a[2] * a[6]) * id, (a[2] * a[3] - a[0] * a[5]) * id,
      c02 * id, (a[1] * a[6] - a[0] * a[7]) * id, (a[0] * a[4] - a[1] * a[3]) * id,
    ]);
  }
}

MaTran3 _chuanHoa(List<Diem> p) {
  var cx = 0.0, cy = 0.0;
  for (final q in p) {
    cx += q.x;
    cy += q.y;
  }
  cx /= p.length;
  cy /= p.length;
  var d = 0.0;
  for (final q in p) {
    d += math.sqrt((q.x - cx) * (q.x - cx) + (q.y - cy) * (q.y - cy));
  }
  d /= p.length;
  final s = d == 0 ? 1.0 : math.sqrt2 / d;
  return MaTran3([s, 0, -s * cx, 0, s, -s * cy, 0, 0, 1]);
}

/// Tìm phép biến đổi phối cảnh đưa [nguon] -> [dich] (>= 4 cặp điểm, bình phương tối thiểu).
MaTran3 timPhoiCanh(List<Diem> nguon, List<Diem> dich) {
  assert(nguon.length == dich.length && nguon.length >= 4);
  final tn = _chuanHoa(nguon), td = _chuanHoa(dich);
  final a = List.generate(8, (_) => List<double>.filled(9, 0)); // [AtA | Atb]
  for (var i = 0; i < nguon.length; i++) {
    final p = tn.bien(nguon[i]), q = td.bien(dich[i]);
    final hang = [
      [p.x, p.y, 1.0, 0.0, 0.0, 0.0, -p.x * q.x, -p.y * q.x, q.x],
      [0.0, 0.0, 0.0, p.x, p.y, 1.0, -p.x * q.y, -p.y * q.y, q.y],
    ];
    for (final r in hang) {
      for (var j = 0; j < 8; j++) {
        for (var k = 0; k < 9; k++) {
          a[j][k] += r[j] * r[k];
        }
      }
    }
  }
  // khử Gauss
  for (var c = 0; c < 8; c++) {
    var piv = c;
    for (var r = c + 1; r < 8; r++) {
      if (a[r][c].abs() > a[piv][c].abs()) piv = r;
    }
    final t = a[c];
    a[c] = a[piv];
    a[piv] = t;
    for (var r = 0; r < 8; r++) {
      if (r == c) continue;
      final f = a[r][c] / a[c][c];
      for (var k = c; k < 9; k++) {
        a[r][k] -= f * a[c][k];
      }
    }
  }
  final h = [for (var i = 0; i < 8; i++) a[i][8] / a[i][i], 1.0];
  return td.nghichDao() * MaTran3(h) * tn;
}
