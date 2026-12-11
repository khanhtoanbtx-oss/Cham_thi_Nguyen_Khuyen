import 'package:material_ui/material_ui.dart';

import '../cham/cham_diem.dart';
import '../du_lieu/excel_io.dart';
import '../du_lieu/kho.dart';
import '../du_lieu/xu_ly.dart';
import '../nen_tang/tien_ich.dart';
import 'man_hinh_dap_an.dart';
import 'man_hinh_ket_qua.dart';
import 'man_hinh_quet.dart';

/// Một kỳ thi: tab bài đã chấm + tab đáp án.
class ManHinhKyThi extends StatelessWidget {
  final KyThi kyThi;
  final bool moTabDapAn;
  const ManHinhKyThi({super.key, required this.kyThi, this.moTabDapAn = false});

  MonThi get mon => Kho.i.monThi[kyThi.maMon]!;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: moTabDapAn ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: Text(kyThi.ten),
          actions: [
            IconButton(
              tooltip: 'Xuất Excel',
              icon: const Icon(Icons.ios_share),
              onPressed: () => _xuatExcel(context),
            ),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Bài đã chấm'), Tab(text: 'Đáp án')]),
        ),
        body: ListenableBuilder(
          listenable: Kho.i,
          builder: (context, _) => TabBarView(children: [_tabBai(context), _tabDapAn(context)]),
        ),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton.extended(
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Chấm bài'),
            onPressed: () => _chamBai(context),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ tab bài làm
  Widget _tabBai(BuildContext context) {
    final ds = [...Kho.i.baiLam(kyThi.id)]..sort((a, b) => a.traLoi.soBaoDanh.compareTo(b.traLoi.soBaoDanh));
    if (ds.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            kyThi.dapAn.isEmpty
                ? 'Hãy nhập đáp án ở tab "Đáp án" trước khi chấm.'
                : 'Chưa có bài nào.\nBấm "Chấm bài" để chụp phiếu bằng camera hoặc chọn ảnh có sẵn.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final diem = <double>[];
    var xemLai = 0;
    for (final b in ds) {
      final da = kyThi.dapAn[b.traLoi.maDe];
      if (da != null) diem.add(cham(b.traLoi, mon, da, daTo: b.daTo).tong);
      if (da == null || (b.canhBao.isNotEmpty && !b.daSua)) xemLai++;
    }
    final tb = diem.isEmpty ? 0 : diem.reduce((a, b) => a + b) / diem.length;
    final sbdTrung = <String>{};
    final daGap = <String>{};
    for (final b in ds) {
      if (!daGap.add(b.traLoi.soBaoDanh)) sbdTrung.add(b.traLoi.soBaoDanh);
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            Chip(label: Text('${ds.length} bài')),
            Chip(label: Text('Điểm TB: ${tb.toStringAsFixed(2)}')),
            if (xemLai > 0)
              Chip(
                avatar: const Icon(Icons.flag, size: 18, color: Colors.orange),
                label: Text('$xemLai cần xem lại'),
              ),
            if (sbdTrung.isNotEmpty)
              Chip(
                avatar: const Icon(Icons.warning_amber, size: 18, color: Colors.red),
                label: Text('Trùng SBD: ${sbdTrung.join(', ')}'),
              ),
          ]),
        ),
        for (final b in ds) _dongBai(context, b, sbdTrung.contains(b.traLoi.soBaoDanh)),
      ],
    );
  }

  Widget _dongBai(BuildContext context, BaiLam b, bool trung) {
    final da = kyThi.dapAn[b.traLoi.maDe];
    final c = da == null ? null : cham(b.traLoi, mon, da, daTo: b.daTo);
    final canXem = da == null || (b.canhBao.isNotEmpty && !b.daSua);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: canXem ? Colors.orange.shade100 : null,
        child: Text(c == null ? '?' : c.tong.toStringAsFixed(c.tong == c.tong.roundToDouble() ? 0 : 2),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
      ),
      title: Text('SBD ${b.traLoi.soBaoDanh}${trung ? '  (trùng)' : ''}'),
      subtitle: Text([
        'Mã đề ${b.traLoi.maDe}',
        if (da == null) 'chưa có đáp án mã đề này',
        if (c != null) 'I: ${c.d1} · II: ${c.d2} · III: ${c.d3}',
        if (b.daSua) 'đã sửa tay',
      ].join(' · ')),
      trailing: canXem ? const Icon(Icons.flag, color: Colors.orange) : null,
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => ManHinhKetQua(kyThi: kyThi, bai: b, moi: false))),
    );
  }

  // ------------------------------------------------------------ tab đáp án
  Widget _tabDapAn(BuildContext context) {
    final ma = kyThi.dapAn.keys.toList()..sort();
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text('Môn ${mon.ten}: phần I ${mon.p1} câu, phần II ${mon.p2} câu, phần III ${mon.p3} câu.'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.tonalIcon(
                onPressed: () => _themMaDe(context), icon: const Icon(Icons.add), label: const Text('Thêm mã đề')),
            OutlinedButton.icon(
                onPressed: () => _nhapExcel(context),
                icon: const Icon(Icons.upload_file),
                label: const Text('Nhập từ Excel')),
            TextButton.icon(
                onPressed: () => _taiMau(context),
                icon: const Icon(Icons.download),
                label: const Text('File Excel mẫu')),
          ]),
        ),
        const SizedBox(height: 8),
        for (final m in ma)
          ListTile(
            leading: const Icon(Icons.key),
            title: Text('Mã đề $m'),
            subtitle: Text(kyThi.dapAn[m]!.day ? 'Đã nhập đủ' : 'Chưa nhập đủ đáp án',
                style: TextStyle(color: kyThi.dapAn[m]!.day ? null : Colors.red)),
            trailing: const Icon(Icons.edit),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => ManHinhDapAn(kyThi: kyThi, maDe: m))),
          ),
      ],
    );
  }

  Future<void> _themMaDe(BuildContext context) async {
    final c = TextEditingController();
    final ma = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Thêm mã đề'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration: const InputDecoration(labelText: 'Mã đề (4 chữ số)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Thêm')),
        ],
      ),
    );
    if (ma == null || !RegExp(r'^\d{1,4}$').hasMatch(ma)) return;
    final m = ma.padLeft(4, '0');
    kyThi.dapAn.putIfAbsent(m, () => DapAn.trong(mon));
    await Kho.i.luuKyThi();
    if (context.mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ManHinhDapAn(kyThi: kyThi, maDe: m)));
    }
  }

  Future<void> _nhapExcel(BuildContext context) async {
    try {
      final chon = await chonFile(anh: false);
      if (chon.isEmpty) return;
      final bytes = chon.first.$2;
      final ds = docDapAnExcel(bytes, mon);
      kyThi.dapAn.addAll(ds);
      await Kho.i.luuKyThi();
      if (context.mounted) _bao(context, 'Đã nhập đáp án ${ds.length} mã đề: ${ds.keys.join(', ')}');
    } on FormatException catch (e) {
      if (context.mounted) _bao(context, 'File không đúng định dạng: ${e.message}');
    } catch (e, st) {
      debugPrint('Lỗi nhập Excel: $e\n$st');
      if (context.mounted) _bao(context, 'Không đọc được file Excel: $e');
    }
  }

  Future<void> _taiMau(BuildContext context) async {
    final bytes = mauDapAnExcel(mon, kyThi.dapAn.keys.toList()..sort());
    await chiaSeFile('dap_an_${mon.ma}.xlsx', bytes, 'File đáp án mẫu môn ${mon.ten}');
  }

  Future<void> _xuatExcel(BuildContext context) async {
    final bai = Kho.i.baiLam(kyThi.id);
    if (bai.isEmpty) {
      _bao(context, 'Chưa có bài nào để xuất');
      return;
    }
    final ten = tenFileAnToan(kyThi.ten);
    await chiaSeFile('ket_qua_$ten.xlsx', xuatKetQua(kyThi, mon, bai), 'Kết quả ${kyThi.ten}');
  }

  // ------------------------------------------------------------ chấm bài
  Future<void> _chamBai(BuildContext context) async {
    if (kyThi.dapAn.isEmpty) {
      _bao(context, 'Hãy nhập đáp án trước khi chấm');
      DefaultTabController.of(context).animateTo(1);
      return;
    }
    final chon = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.camera_alt),
            title: const Text('Chụp bằng camera'),
            subtitle: Text(laWeb ? 'Mở camera của máy, chụp rõ cả 4 ô vuông góc' : 'Tự chụp khi thấy đủ 4 góc phiếu'),
            onTap: () => Navigator.pop(c, 0),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Chọn ảnh có sẵn'),
            subtitle: const Text('Chấm hàng loạt nhiều ảnh một lúc'),
            onTap: () => Navigator.pop(c, 1),
          ),
        ]),
      ),
    );
    if (!context.mounted) return;
    if (chon == 0 && laWeb) {
      await _chupWeb(context);
    } else if (chon == 0) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ManHinhQuet(kyThi: kyThi)));
    } else if (chon == 1) {
      await _chamTuAnh(context);
    }
  }

  /// Web: chụp bằng camera gốc của máy, chấm, xem kết quả, rồi hỏi chụp tiếp.
  Future<void> _chupWeb(BuildContext context) async {
    while (context.mounted) {
      final bytes = await chupAnhCamera();
      if (bytes == null || !context.mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const AlertDialog(
          content: Row(children: [CircularProgressIndicator(), SizedBox(width: 16), Text('Đang chấm...')]),
        ),
      );
      final kq = await xuLyAnh(bytes, Kho.i.mauPhieuJson);
      if (!context.mounted) return;
      Navigator.pop(context);
      if (kq.loi != null) {
        final lai = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Không đọc được phiếu'),
            content: Text('${kq.loi}.\nHãy chụp lại: đủ 4 ô vuông góc, đủ sáng, không rung.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Chụp lại')),
            ],
          ),
        );
        if (lai != true) return;
        continue;
      }
      final bai = BaiLam(Kho.i.taoId(), kyThi.id, kq.traLoi!, kq.daTo, kq.canhBao, kq.nguong, DateTime.now());
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => ManHinhKetQua(kyThi: kyThi, bai: bai, moi: true, anhMoi: kq.anhJpg)),
      );
      if (!context.mounted) return;
      final tiep = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Chấm bài tiếp theo?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Xong')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Chụp phiếu tiếp')),
          ],
        ),
      );
      if (tiep != true) return;
    }
  }

  Future<void> _chamTuAnh(BuildContext context) async {
    final files = await chonFile(anh: true, nhieu: true);
    if (files.isEmpty || !context.mounted) return;
    final tienDo = ValueNotifier<String>('Đang chấm...');
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Expanded(child: ValueListenableBuilder(valueListenable: tienDo, builder: (_, v, _) => Text(v))),
        ]),
      ),
    );
    var ok = 0;
    final loi = <String>[];
    for (var i = 0; i < files.length; i++) {
      final (ten, bytes) = files[i];
      tienDo.value = 'Đang chấm ${i + 1}/${files.length}\n$ten';
      final kq = await xuLyAnh(bytes, Kho.i.mauPhieuJson);
      if (kq.loi != null) {
        loi.add('$ten: ${kq.loi}');
        continue;
      }
      await Kho.i.themBai(
        BaiLam(Kho.i.taoId(), kyThi.id, kq.traLoi!, kq.daTo, kq.canhBao, kq.nguong, DateTime.now()),
        kq.anhJpg!,
      );
      ok++;
    }
    if (!context.mounted) return;
    Navigator.pop(context);
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Đã chấm $ok/${files.length} ảnh'),
        content: loi.isEmpty
            ? const Text('Các bài có cờ cam cần giáo viên xem lại.')
            : SingleChildScrollView(child: Text('Không đọc được:\n${loi.join('\n')}')),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }

  void _bao(BuildContext context, String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
}
