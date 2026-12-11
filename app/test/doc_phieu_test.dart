import 'dart:convert';
import 'dart:io';

import 'package:cham_thi_nk/omr/doc_phieu.dart';
import 'package:cham_thi_nk/omr/giai_ma_anh.dart';
import 'package:cham_thi_nk/omr/mau_phieu.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mau = MauPhieu.tuJson(File('assets/phieu_toa_do.json').readAsStringSync());
  final that = jsonDecode(File('test/du_lieu/dap_an_that.json').readAsStringSync()) as Map<String, dynamic>;
  final anh = Directory('test/du_lieu').listSync().whereType<File>().where((f) => f.path.endsWith('.jpg')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  List<String> doc(KetQuaDoc kq) => [
        kq.soBaoDanh,
        kq.maDe,
        ...kq.phan1.take(12),
        ...kq.phan2.take(4).map((y) => 'abcd'.split('').map((k) => y[k]!.isEmpty ? '_' : y[k]!).join()),
        ...kq.phan3.take(6),
      ];

  for (final f in anh) {
    final ten = f.uri.pathSegments.last;
    for (final xoay in [0, 1]) {
      test('$ten${xoay == 1 ? ' (xoay 90°)' : ''}', () {
        final g = anhXamTuBytes(f.readAsBytesSync()).xoay90(xoay);
        final sw = Stopwatch()..start();
        final kq = docPhieu(g, mau);
        final t = that[ten] as Map<String, dynamic>;
        final dung = [
          t['sbd'], t['ma_de'], ...(t['p1'] as List), ...(t['p2'] as List), ...(t['p3'] as List)
        ].cast<String>();
        expect(doc(kq), dung);
        expect(kq.canhBao, isEmpty);
        // ignore: avoid_print
        print('$ten xoay=$xoay: ${sw.elapsedMilliseconds} ms, ngưỡng ${kq.nguong.toStringAsFixed(2)}');
      });
    }
  }
}
