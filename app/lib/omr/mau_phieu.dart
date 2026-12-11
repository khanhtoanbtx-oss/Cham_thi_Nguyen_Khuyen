import 'dart:convert';

import 'hinh_hoc.dart';

/// Tọa độ các ô của mẫu phiếu (đọc từ phieu_toa_do.json do tao_phieu.py sinh ra).
class MauPhieu {
  final String phienBan;
  final double rong, cao, banKinh;
  final double kichThuocMarker;
  final List<Diem> marker; // trên-trái, trên-phải, dưới-phải, dưới-trái (mm)
  final Map<String, Diem> markerPhu;
  final Diem dauDinhHuong;
  final List<Map<String, Diem>> soBaoDanh, maDe; // [cột]{"0".."9"}
  final List<Map<String, Diem>> phan1; // [câu]{A..D}
  final List<Map<String, Map<String, Diem>>> phan2; // [câu]{a..d}{D,S}
  final List<List<Map<String, Diem>>> phan3; // [câu][cột]{"-", ",", "0".."9"}

  MauPhieu._(this.phienBan, this.rong, this.cao, this.banKinh, this.kichThuocMarker, this.marker,
      this.markerPhu, this.dauDinhHuong, this.soBaoDanh, this.maDe, this.phan1, this.phan2, this.phan3);

  static Diem _d(dynamic v) => Diem((v[0] as num).toDouble(), (v[1] as num).toDouble());
  static Map<String, Diem> _m(dynamic v) =>
      (v as Map<String, dynamic>).map((k, x) => MapEntry(k, _d(x)));

  factory MauPhieu.tuJson(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    final mk = j['marker'] as Map<String, dynamic>;
    final phu = Map<String, dynamic>.from(j['marker_phu'])..remove('kich_thuoc');
    return MauPhieu._(
      j['phien_ban'] as String,
      (j['trang'][0] as num).toDouble(),
      (j['trang'][1] as num).toDouble(),
      (j['ban_kinh_o'] as num).toDouble(),
      (mk['kich_thuoc'] as num).toDouble(),
      [_d(mk['tren_trai']), _d(mk['tren_phai']), _d(mk['duoi_phai']), _d(mk['duoi_trai'])],
      phu.map((k, v) => MapEntry(k, _d(v))),
      _d(j['dau_dinh_huong']['tam']),
      [for (final c in j['so_bao_danh']) _m(c)],
      [for (final c in j['ma_de']) _m(c)],
      [for (final q in j['phan_1']) _m(q['o'])],
      [
        for (final q in j['phan_2'])
          (q['y'] as Map<String, dynamic>).map((k, v) => MapEntry(k, _m(v)))
      ],
      [
        for (final q in j['phan_3']) [for (final c in q['cot']) _m(c)]
      ],
    );
  }
}
