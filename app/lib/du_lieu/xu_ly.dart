import 'dart:isolate';
import 'dart:typed_data';

import '../cham/cham_diem.dart';
import '../omr/doc_phieu.dart';
import '../omr/giai_ma_anh.dart';
import '../omr/mau_phieu.dart';

/// Kết quả xử lý 1 ảnh (gửi được qua isolate).
class KetQuaXuLy {
  final TraLoi? traLoi;
  final List<String> daTo, canhBao;
  final double nguong;
  final Uint8List? anhJpg;
  final String? loi;
  KetQuaXuLy({this.traLoi, this.daTo = const [], this.canhBao = const [], this.nguong = 0, this.anhJpg, this.loi});
}

KetQuaXuLy xuLyDongBo(Uint8List bytes, String mauJson) {
  try {
    final mau = MauPhieu.tuJson(mauJson);
    final kq = docPhieu(anhXamTuBytes(bytes), mau);
    return KetQuaXuLy(
      traLoi: TraLoi(
        kq.soBaoDanh,
        kq.maDe,
        kq.phan1,
        [for (final y in kq.phan2) 'abcd'.split('').map((k) => (y[k] ?? '').isEmpty ? '_' : y[k]!).join()],
        kq.phan3,
      ),
      daTo: [for (final e in kq.diem.entries) if (e.value.v >= kq.nguong) e.key],
      canhBao: kq.canhBao,
      nguong: kq.nguong,
      anhJpg: jpegTuAnhXam(kq.anhNan),
    );
  } on LoiDocPhieu catch (e) {
    return KetQuaXuLy(loi: e.thongBao);
  } catch (e) {
    return KetQuaXuLy(loi: 'Lỗi xử lý ảnh: $e');
  }
}

/// Xử lý ảnh trong isolate riêng để giao diện không bị đứng.
Future<KetQuaXuLy> xuLyAnh(Uint8List bytes, String mauJson) => Isolate.run(() => xuLyDongBo(bytes, mauJson));
