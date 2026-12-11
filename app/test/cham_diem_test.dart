import 'dart:convert';
import 'dart:io';

import 'package:cham_thi_nk/cham/cham_diem.dart';
import 'package:cham_thi_nk/du_lieu/excel_io.dart';
import 'package:cham_thi_nk/du_lieu/kho.dart';
import 'package:cham_thi_nk/du_lieu/xu_ly.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final monThi = MonThi.tuJson(File('assets/mon_thi.json').readAsStringSync());
  final toan = monThi['Toan']!;
  final mauJson = File('assets/phieu_toa_do.json').readAsStringSync();
  final dapAn = docDapAnExcel(File('test/du_lieu/dap_an_thu.xlsx').readAsBytesSync(), toan);

  test('đọc file đáp án Excel do bản Python tạo', () {
    expect(dapAn.keys.toSet(), {'0101', '0102', '0213'});
    final d = dapAn['0101']!;
    expect(d.p1.length, 12);
    expect(d.p2.every((s) => RegExp(r'^[ĐS]{4}$').hasMatch(s)), isTrue);
    expect(d.p3.length, 6);
    expect(d.day, isTrue);
  });

  test('so sánh đáp số phần III', () {
    expect(bangNhauP3('-1,5', '-1,5'), isTrue);
    expect(bangNhauP3('1,50', '1,5'), isTrue);
    expect(bangNhauP3('0,25', '0.25'), isTrue);
    expect(bangNhauP3('12', '012'), isTrue);
    expect(bangNhauP3('', '0'), isFalse);
    expect(bangNhauP3('X', '1'), isFalse);
    expect(bangNhauP3('1,6', '1,5'), isFalse);
  });

  test('thang điểm phần II (1/2/3/4 ý đúng)', () {
    final da = DapAn(List.filled(12, 'A'), List.filled(4, 'ĐĐĐĐ'), List.filled(6, '1'));
    TraLoi tl(String p2) => TraLoi('1', '0101', List.filled(12, ''), [p2, 'SSSS', 'SSSS', 'SSSS'], List.filled(6, ''));
    expect(cham(tl('ĐSSS'), toan, da).d2, 0.1);
    expect(cham(tl('ĐĐSS'), toan, da).d2, 0.25);
    expect(cham(tl('ĐĐĐS'), toan, da).d2, 0.5);
    expect(cham(tl('ĐĐĐĐ'), toan, da).d2, 1.0);
    expect(cham(tl('____'), toan, da).d2, 0.0);
  });

  test('chấm trọn quy trình: điểm khớp với bản Python', () {
    final py = moExcel(File('test/du_lieu/ket_qua_python.xlsx').readAsBytesSync()).tables['Kết quả']!;
    final diemPy = <String, double>{};
    for (final r in py.rows.skip(1)) {
      final ten = r[1]!.value.toString();
      final v = r[7]!.value;
      diemPy[ten] = v is DoubleCellValue ? v.value : (v as IntCellValue).value.toDouble();
    }
    final anh = Directory('test/du_lieu').listSync().whereType<File>().where((f) => f.path.endsWith('.jpg'));
    final bai = <BaiLam>[];
    for (final f in anh) {
      final ten = f.uri.pathSegments.last;
      final kq = xuLyDongBo(f.readAsBytesSync(), mauJson);
      expect(kq.loi, isNull, reason: ten);
      final da = dapAn[kq.traLoi!.maDe]!;
      final c = cham(kq.traLoi!, toan, da, daTo: kq.daTo);
      expect(c.tong, diemPy[ten], reason: ten);
      expect(kq.anhJpg!.length, greaterThan(10000));
      bai.add(BaiLam(ten, 'k', kq.traLoi!, kq.daTo, kq.canhBao, kq.nguong, DateTime(2026)));
    }
    // lưu/đọc JSON
    final lai = BaiLam.fromJson(jsonDecode(jsonEncode(bai.first.toJson())));
    expect(lai.traLoi.toJson(), bai.first.traLoi.toJson());
    // xuất Excel
    final k = KyThi('k', 'Thi thử', 'Toan', DateTime(2026), dapAn);
    final x = Excel.decodeBytes(xuatKetQua(k, toan, bai));
    expect(x.tables['Kết quả']!.maxRows, bai.length + 1);
    expect(x.tables['Chi tiết']!.maxRows, bai.length + 1);
    File('/tmp/claude-0/s/934816976492/scratchpad/ket_qua_dart.xlsx').writeAsBytesSync(xuatKetQua(k, toan, bai));
  });

  test('tên file không dấu', () {
    expect(tenFileAnToan('Thi thử lần 1 – 12A1'), 'Thi_thu_lan_1_12A1');
    expect(tenFileAnToan('Kiểm tra ĐỊA LÍ'), 'Kiem_tra_DIA_LI');
  });

  test('file Excel đáp án mẫu đọc lại được', () {
    final b = mauDapAnExcel(toan, ['0101']);
    final ex = Excel.decodeBytes(b);
    expect(ex.tables['Đáp án']!.rows.first.length, 1 + 12 + 4 + 6);
  });
}
