import 'dart:convert';

/// Cấu hình một môn: số câu mỗi phần và thang điểm (từ assets/mon_thi.json).
class MonThi {
  final String ma, ten;
  final int p1, p2, p3;
  final double diemP1, diemP3;
  final List<double> diemP2; // điểm khi đúng 1, 2, 3, 4 ý
  MonThi(this.ma, this.ten, this.p1, this.p2, this.p3, this.diemP1, this.diemP2, this.diemP3);

  static Map<String, MonThi> tuJson(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    return {
      for (final e in j.entries)
        if (!e.key.startsWith('_'))
          e.key: MonThi(
            e.key,
            e.value['ten'],
            e.value['phan_1'],
            e.value['phan_2'],
            e.value['phan_3'],
            (e.value['diem_p1'] as num).toDouble(),
            [for (final v in e.value['diem_p2']) (v as num).toDouble()],
            (e.value['diem_p3'] as num).toDouble(),
          )
    };
  }

  List<String> get tenCot => [
        for (var i = 1; i <= p1; i++) 'I.$i',
        for (var i = 1; i <= p2; i++) 'II.$i',
        for (var i = 1; i <= p3; i++) 'III.$i',
      ];
}

/// Đáp án một mã đề.
class DapAn {
  List<String> p1; // A..D
  List<String> p2; // "ĐSĐS"
  List<String> p3; // "-1,5"
  DapAn(this.p1, this.p2, this.p3);
  factory DapAn.trong(MonThi m) =>
      DapAn(List.filled(m.p1, ''), List.filled(m.p2, ''), List.filled(m.p3, ''));

  /// Điều chỉnh độ dài cho khớp số câu của môn.
  void khop(MonThi m) {
    List<String> f(List<String> l, int n) => [for (var i = 0; i < n; i++) i < l.length ? l[i] : ''];
    p1 = f(p1, m.p1);
    p2 = f(p2, m.p2);
    p3 = f(p3, m.p3);
  }

  bool get day => [...p1, ...p3].every((e) => e.isNotEmpty) && p2.every((e) => e.length == 4);

  Map<String, dynamic> toJson() => {'p1': p1, 'p2': p2, 'p3': p3};
  factory DapAn.fromJson(Map<String, dynamic> j) => DapAn(
      List<String>.from(j['p1']), List<String>.from(j['p2']), List<String>.from(j['p3']));
}

/// Câu trả lời của thí sinh (đọc từ phiếu, giáo viên có thể sửa).
class TraLoi {
  String soBaoDanh, maDe;
  List<String> p1; // 'A'..'D', '' trống, 'X' tô nhiều
  List<String> p2; // 4 kí tự Đ/S/_/X cho ý a..d
  List<String> p3; // đáp số, 'X' = không hợp lệ
  TraLoi(this.soBaoDanh, this.maDe, this.p1, this.p2, this.p3);

  Map<String, dynamic> toJson() => {'sbd': soBaoDanh, 'ma_de': maDe, 'p1': p1, 'p2': p2, 'p3': p3};
  factory TraLoi.fromJson(Map<String, dynamic> j) => TraLoi(j['sbd'], j['ma_de'], List<String>.from(j['p1']),
      List<String>.from(j['p2']), List<String>.from(j['p3']));
}

enum MauKhoanh { dung, sai, boSot }

class KetQuaCham {
  final double d1, d2, d3;
  final List<bool> dungTungCau; // theo thứ tự MonThi.tenCot
  final Map<String, MauKhoanh> khoanh; // key ô (như trong KetQuaDoc.diem) -> màu
  KetQuaCham(this.d1, this.d2, this.d3, this.dungTungCau, this.khoanh);
  double get tong => _lam(d1 + d2 + d3);
}

double _lam(double v) => (v * 100).round() / 100;

String _chuanP3(String s) => s.replaceAll('.', ',').replaceAll(' ', '').replaceAll('−', '-');

bool bangNhauP3(String hs, String da) {
  final a = _chuanP3(hs), b = _chuanP3(da);
  if (a.isEmpty || a == 'X') return false;
  if (a == b) return true;
  final x = double.tryParse(a.replaceAll(',', '.')), y = double.tryParse(b.replaceAll(',', '.'));
  return x != null && y != null && (x - y).abs() < 1e-9;
}

/// [daTo]: các ô đọc được là đã tô (để khoanh màu phần III đúng vị trí cột).
KetQuaCham cham(TraLoi tl, MonThi mon, DapAn da, {List<String> daTo = const []}) {
  var d1 = 0.0, d2 = 0.0, d3 = 0.0;
  final dung = <bool>[];
  final k = <String, MauKhoanh>{};
  for (var i = 0; i < mon.p1; i++) {
    final hs = i < tl.p1.length ? tl.p1[i] : '', dap = da.p1[i];
    final ok = hs.isNotEmpty && hs == dap;
    if (ok) d1 += mon.diemP1;
    dung.add(ok);
    if ('ABCD'.contains(hs) && hs.isNotEmpty) k['p1_${i + 1}_$hs'] = ok ? MauKhoanh.dung : MauKhoanh.sai;
    if (!ok && 'ABCD'.contains(dap) && dap.isNotEmpty) k['p1_${i + 1}_$dap'] = MauKhoanh.boSot;
  }
  for (var i = 0; i < mon.p2; i++) {
    final hs = i < tl.p2.length ? tl.p2[i].padRight(4, '_') : '____', dap = da.p2[i].padRight(4, '?');
    var so = 0;
    for (var j = 0; j < 4; j++) {
      final y = 'abcd'[j];
      final ok = (hs[j] == 'Đ' || hs[j] == 'S') && hs[j] == dap[j];
      if (ok) so++;
      if (hs[j] == 'Đ' || hs[j] == 'S') {
        k['p2_${i + 1}${y}_${hs[j] == 'Đ' ? 'D' : 'S'}'] = ok ? MauKhoanh.dung : MauKhoanh.sai;
      }
      if (!ok && (dap[j] == 'Đ' || dap[j] == 'S')) {
        k['p2_${i + 1}${y}_${dap[j] == 'Đ' ? 'D' : 'S'}'] = MauKhoanh.boSot;
      }
    }
    if (so > 0) d2 += mon.diemP2[so - 1];
    dung.add(so == 4);
  }
  for (var i = 0; i < mon.p3; i++) {
    final hs = i < tl.p3.length ? tl.p3[i] : '';
    final ok = bangNhauP3(hs, da.p3[i]);
    if (ok) d3 += mon.diemP3;
    dung.add(ok);
    for (final key in daTo) {
      if (key.startsWith('p3_${i + 1}_')) k[key] = ok ? MauKhoanh.dung : MauKhoanh.sai;
    }
  }
  return KetQuaCham(_lam(d1), _lam(d2), _lam(d3), dung, k);
}

/// Câu thí sinh tô nhưng không thuộc đề của môn (để cảnh báo).
List<String> cauNgoaiDe(TraLoi tl, MonThi mon) => [
      for (var i = mon.p1; i < tl.p1.length; i++)
        if (tl.p1[i].isNotEmpty) 'I.${i + 1}',
      for (var i = mon.p2; i < tl.p2.length; i++)
        if (tl.p2[i].replaceAll('_', '').isNotEmpty) 'II.${i + 1}',
      for (var i = mon.p3; i < tl.p3.length; i++)
        if (tl.p3[i].isNotEmpty) 'III.${i + 1}',
    ];
