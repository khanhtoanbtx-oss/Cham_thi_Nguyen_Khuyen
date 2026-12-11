import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../cham/cham_diem.dart';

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

/// Lưu trữ đơn giản bằng file JSON trong thư mục tài liệu của app.
class Kho extends ChangeNotifier {
  Kho._();
  static final Kho i = Kho._();

  late Directory _goc;
  late Map<String, MonThi> monThi;
  late String mauPhieuJson;
  final List<KyThi> kyThi = [];
  final Map<String, List<BaiLam>> _bai = {};

  /// [thuMuc]: chỉ dùng khi kiểm thử (mặc định là thư mục tài liệu của app).
  Future<void> khoiTao({String? thuMuc}) async {
    monThi = MonThi.tuJson(await rootBundle.loadString('assets/mon_thi.json'));
    mauPhieuJson = await rootBundle.loadString('assets/phieu_toa_do.json');
    _goc = Directory('${thuMuc ?? (await getApplicationDocumentsDirectory()).path}/cham_thi');
    await Directory('${_goc.path}/anh').create(recursive: true);
    final f = File('${_goc.path}/ky_thi.json');
    if (await f.exists()) {
      kyThi.addAll([for (final j in jsonDecode(await f.readAsString())) KyThi.fromJson(j)]);
    }
  }

  String taoId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  Future<void> luuKyThi() async {
    await File('${_goc.path}/ky_thi.json').writeAsString(jsonEncode([for (final k in kyThi) k.toJson()]));
    notifyListeners();
  }

  Future<void> xoaKyThi(KyThi k) async {
    for (final b in baiLam(k.id)) {
      final f = File(duongDanAnh(b.id));
      if (await f.exists()) await f.delete();
    }
    final f = File('${_goc.path}/bai_${k.id}.json');
    if (await f.exists()) await f.delete();
    _bai.remove(k.id);
    kyThi.remove(k);
    await luuKyThi();
  }

  List<BaiLam> baiLam(String kyThiId) {
    return _bai.putIfAbsent(kyThiId, () {
      final f = File('${_goc.path}/bai_$kyThiId.json');
      if (!f.existsSync()) return [];
      return [for (final j in jsonDecode(f.readAsStringSync())) BaiLam.fromJson(j)];
    });
  }

  Future<void> _luuBai(String kyThiId) async {
    await File('${_goc.path}/bai_$kyThiId.json')
        .writeAsString(jsonEncode([for (final b in baiLam(kyThiId)) b.toJson()]));
    notifyListeners();
  }

  String duongDanAnh(String baiId) => '${_goc.path}/anh/$baiId.jpg';

  Future<void> themBai(BaiLam b, Uint8List anhJpg) async {
    await File(duongDanAnh(b.id)).writeAsBytes(anhJpg);
    baiLam(b.kyThiId).add(b);
    await _luuBai(b.kyThiId);
  }

  Future<void> capNhatBai(BaiLam b) => _luuBai(b.kyThiId);

  Future<void> xoaBai(BaiLam b) async {
    final f = File(duongDanAnh(b.id));
    if (await f.exists()) await f.delete();
    baiLam(b.kyThiId).removeWhere((x) => x.id == b.id);
    await _luuBai(b.kyThiId);
  }

  Future<File> fileTam(String ten, List<int> bytes) async {
    final d = await getTemporaryDirectory();
    return File('${d.path}/$ten').writeAsBytes(bytes);
  }
}
