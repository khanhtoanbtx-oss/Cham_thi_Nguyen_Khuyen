import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../cham/cham_diem.dart';
import '../nen_tang/luu_tru.dart';

class KyThi {
  final String id;
  String ten, maMon;
  final DateTime ngayTao;
  final Map<String, DapAn> dapAn; // mã đề -> đáp án
  KyThi(this.id, this.ten, this.maMon, this.ngayTao, this.dapAn);

  Map<String, dynamic> toJson() => {
        'id': id,
        'ten': ten,
        'mon': maMon,
        'ngay': ngayTao.toIso8601String(),
        'dap_an': dapAn.map((k, v) => MapEntry(k, v.toJson())),
      };
  factory KyThi.fromJson(Map<String, dynamic> j) => KyThi(
        j['id'],
        j['ten'],
        j['mon'],
        DateTime.parse(j['ngay']),
        (j['dap_an'] as Map<String, dynamic>).map((k, v) => MapEntry(k, DapAn.fromJson(v))),
      );
}

class BaiLam {
  final String id, kyThiId;
  final TraLoi traLoi;
  final List<String> daTo; // các ô đọc là đã tô
  final List<String> canhBao;
  final double nguong;
  final DateTime thoiGian;
  bool daSua; // giáo viên đã sửa tay
  BaiLam(this.id, this.kyThiId, this.traLoi, this.daTo, this.canhBao, this.nguong, this.thoiGian,
      {this.daSua = false});

  Map<String, dynamic> toJson() => {
        'id': id,
        'ky_thi': kyThiId,
        'tra_loi': traLoi.toJson(),
        'da_to': daTo,
        'canh_bao': canhBao,
        'nguong': nguong,
        'tg': thoiGian.toIso8601String(),
        'da_sua': daSua,
      };
  factory BaiLam.fromJson(Map<String, dynamic> j) => BaiLam(
        j['id'],
        j['ky_thi'],
        TraLoi.fromJson(j['tra_loi']),
        List<String>.from(j['da_to']),
        List<String>.from(j['canh_bao']),
        (j['nguong'] as num).toDouble(),
        DateTime.parse(j['tg']),
        daSua: j['da_sua'] ?? false,
      );
}

/// Dữ liệu của app: kỳ thi, đáp án, bài đã chấm, ảnh phiếu đã nắn.
/// Lưu bằng file (điện thoại) hoặc IndexedDB (trình duyệt) qua [LuuTru].
class Kho extends ChangeNotifier {
  Kho._();
  static final Kho i = Kho._();

  late LuuTru _lt;
  late Map<String, MonThi> monThi;
  late String mauPhieuJson;
  final List<KyThi> kyThi = [];
  final Map<String, List<BaiLam>> _bai = {};

  /// [thuMuc]: chỉ dùng khi kiểm thử (mặc định là thư mục tài liệu của app).
  Future<void> khoiTao({String? thuMuc}) async {
    monThi = MonThi.tuJson(await rootBundle.loadString('assets/mon_thi.json'));
    mauPhieuJson = await rootBundle.loadString('assets/phieu_toa_do.json');
    _lt = await LuuTru.mo(thuMuc: thuMuc);
    final s = await _lt.docChu('ky_thi.json');
    if (s != null) kyThi.addAll([for (final j in jsonDecode(s)) KyThi.fromJson(j)]);
    for (final k in kyThi) {
      final b = await _lt.docChu('bai_${k.id}.json');
      _bai[k.id] = b == null ? [] : [for (final j in jsonDecode(b)) BaiLam.fromJson(j)];
    }
  }

  String taoId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  Future<void> luuKyThi() async {
    await _lt.ghiChu('ky_thi.json', jsonEncode([for (final k in kyThi) k.toJson()]));
    notifyListeners();
  }

  Future<void> xoaKyThi(KyThi k) async {
    for (final b in baiLam(k.id)) {
      await _lt.xoa(_khoaAnh(b.id));
    }
    await _lt.xoa('bai_${k.id}.json');
    _bai.remove(k.id);
    kyThi.remove(k);
    await luuKyThi();
  }

  List<BaiLam> baiLam(String kyThiId) => _bai.putIfAbsent(kyThiId, () => []);

  Future<void> _luuBai(String kyThiId) async {
    await _lt.ghiChu('bai_$kyThiId.json', jsonEncode([for (final b in baiLam(kyThiId)) b.toJson()]));
    notifyListeners();
  }

  String _khoaAnh(String baiId) => 'anh/$baiId.jpg';

  Future<Uint8List?> docAnh(String baiId) => _lt.docBytes(_khoaAnh(baiId));

  Future<void> themBai(BaiLam b, Uint8List anhJpg) async {
    await _lt.ghiBytes(_khoaAnh(b.id), anhJpg);
    baiLam(b.kyThiId).add(b);
    await _luuBai(b.kyThiId);
  }

  Future<void> capNhatBai(BaiLam b) => _luuBai(b.kyThiId);

  Future<void> xoaBai(BaiLam b) async {
    await _lt.xoa(_khoaAnh(b.id));
    baiLam(b.kyThiId).removeWhere((x) => x.id == b.id);
    await _luuBai(b.kyThiId);
  }
}
