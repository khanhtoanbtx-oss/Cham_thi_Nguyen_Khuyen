// Chụp ảnh giao diện các màn hình để xem bố cục (không phải kiểm thử chức năng).
// Chạy: flutter test test_giao_dien --dart-define=RA=/thu/muc/luu/anh
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cham_thi_nk/cham/cham_diem.dart';
import 'package:cham_thi_nk/du_lieu/excel_io.dart';
import 'package:cham_thi_nk/du_lieu/kho.dart';
import 'package:cham_thi_nk/du_lieu/xu_ly.dart';
import 'package:cham_thi_nk/giao_dien/man_hinh_chinh.dart';
import 'package:cham_thi_nk/giao_dien/man_hinh_dap_an.dart';
import 'package:cham_thi_nk/giao_dien/man_hinh_ket_qua.dart';
import 'package:cham_thi_nk/giao_dien/man_hinh_ky_thi.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ra = String.fromEnvironment('RA', defaultValue: '/tmp');

Future<void> chup(WidgetTester t, String ten) async {
  debugPrint('chụp $ten');
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  final ro = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('khung')));
  await t.runAsync(() async {
    final im = await ro.toImage(pixelRatio: 1);
    final b = await im.toByteData(format: ui.ImageByteFormat.png);
    File('$ra/$ten.png').writeAsBytesSync(b!.buffer.asUint8List());
  });
}

Widget khung(Widget w) => RepaintBoundary(
      key: const Key('khung'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F3A6E)),
          fontFamily: 'DejaVu',
        ),
        home: w,
      ),
    );

void main() {
  testWidgets('chụp giao diện', (t) async {
    await t.runAsync(() async {
      final f = FontLoader('DejaVu')
        ..addFont(Future.value(
            ByteData.sublistView(File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf').readAsBytesSync())));
      await f.load();
      final tmp = await Directory.systemTemp.createTemp('kho');
      await Kho.i.khoiTao(thuMuc: tmp.path);
      debugPrint('khởi tạo xong');
    });
    t.view.physicalSize = const Size(1080, 2280);
    t.view.devicePixelRatio = 2.75;
    final kho = Kho.i;
    final toan = kho.monThi['Toan']!;
    final dapAn = docDapAnExcel(File('test/du_lieu/dap_an_thu.xlsx').readAsBytesSync(), toan);
    final k = KyThi('k1', 'Thi thử lần 1 – 12A1', 'Toan', DateTime(2026, 12, 10), dapAn);
    kho.kyThi.addAll([k, KyThi('k2', 'Kiểm tra 15 phút Tiếng Anh', 'Ngoai_ngu', DateTime(2026, 12, 1), {})]);
    late BaiLam baiDau;
    await t.runAsync(() async {
      await kho.luuKyThi();
      var dau = true;
      for (final f in Directory('test/du_lieu').listSync().whereType<File>().where((f) => f.path.endsWith('.jpg'))) {
        final kq = xuLyDongBo(f.readAsBytesSync(), kho.mauPhieuJson);
        final b = BaiLam(kho.taoId(), k.id, kq.traLoi!, kq.daTo, [...kq.canhBao], kq.nguong, DateTime.now());
        await kho.themBai(b, kq.anhJpg!);
        if (dau) baiDau = b;
        dau = false;
      }
      baiDau.canhBao.add('I.5: tô mờ/chưa rõ'); // để xem giao diện cảnh báo
      debugPrint('đã chấm ảnh mẫu');
    });

    await t.pumpWidget(khung(const ManHinhChinh()));
    await chup(t, '1_man_hinh_chinh');
    await t.pumpWidget(khung(ManHinhKyThi(kyThi: k)));
    await chup(t, '2_bai_da_cham');
    await t.tap(find.text('Đáp án'));
    await chup(t, '3_tab_dap_an');
    await t.pumpWidget(khung(ManHinhDapAn(kyThi: k, maDe: '0101')));
    await chup(t, '4_sua_dap_an');
    final anh = File(kho.duongDanAnh(baiDau.id)).readAsBytesSync();
    await t.pumpWidget(khung(ManHinhKetQua(kyThi: k, bai: baiDau, moi: true, anhMoi: anh)));
    await t.runAsync(() => precacheImage(MemoryImage(anh), t.element(find.byType(ManHinhKetQua))));
    await chup(t, '5_ket_qua');
    await t.drag(find.byType(ListView), const Offset(0, -1400));
    await chup(t, '6_ket_qua_cuon');
  }, timeout: const Timeout(Duration(minutes: 4)));
}
