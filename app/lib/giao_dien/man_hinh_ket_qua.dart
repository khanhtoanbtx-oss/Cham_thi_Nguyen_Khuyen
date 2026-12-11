import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../cham/cham_diem.dart';
import '../du_lieu/kho.dart';
import '../omr/doc_phieu.dart';
import '../omr/hinh_hoc.dart';
import '../omr/mau_phieu.dart';

final MauPhieu _mau = MauPhieu.tuJson(Kho.i.mauPhieuJson);
final Map<String, Diem> _toaDo = toaDoO(_mau);

/// Xem kết quả 1 bài: ảnh đã khoanh, điểm, cảnh báo; giáo viên sửa tay được.
/// [moi] = vừa chụp, chưa lưu (trả về true nếu đã lưu).
class ManHinhKetQua extends StatefulWidget {
  final KyThi kyThi;
  final BaiLam bai;
  final bool moi;
  final Uint8List? anhMoi;
  const ManHinhKetQua({super.key, required this.kyThi, required this.bai, required this.moi, this.anhMoi});

  @override
  State<ManHinhKetQua> createState() => _ManHinhKetQuaState();
}

class _ManHinhKetQuaState extends State<ManHinhKetQua> {
  late final MonThi mon = Kho.i.monThi[widget.kyThi.maMon]!;
  TraLoi get tl => widget.bai.traLoi;
  bool _daDoi = false;
  late final Future<Uint8List?> _anhLuu = Kho.i.docAnh(widget.bai.id);

  void _doi(VoidCallback f) => setState(() {
        f();
        _daDoi = true;
      });

  Future<void> _luu() async {
    final b = widget.bai;
    if (_daDoi) b.daSua = true;
    if (widget.moi) {
      final trung = Kho.i.baiLam(widget.kyThi.id).where((x) => x.traLoi.soBaoDanh == tl.soBaoDanh).toList();
      if (trung.isNotEmpty) {
        final chon = await showDialog<int>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Trùng số báo danh'),
            content: Text('Đã có bài của SBD ${tl.soBaoDanh}. Thay bài cũ bằng bài này?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, 0), child: const Text('Hủy')),
              TextButton(onPressed: () => Navigator.pop(c, 1), child: const Text('Giữ cả hai')),
              FilledButton(onPressed: () => Navigator.pop(c, 2), child: const Text('Thay bài cũ')),
            ],
          ),
        );
        if (chon == null || chon == 0) return;
        if (chon == 2) {
          for (final x in trung) {
            await Kho.i.xoaBai(x);
          }
        }
      }
      await Kho.i.themBai(b, widget.anhMoi!);
    } else {
      await Kho.i.capNhatBai(b);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final da = widget.kyThi.dapAn[tl.maDe];
    final c = da == null ? null : cham(tl, mon, da, daTo: widget.bai.daTo);
    final ngoaiDe = cauNgoaiDe(tl, mon);
    final anh = widget.anhMoi != null
        ? Image.memory(widget.anhMoi!, gaplessPlayback: true)
        : FutureBuilder(
            future: _anhLuu,
            builder: (_, s) => s.data == null
                ? const AspectRatio(aspectRatio: 210 / 297, child: Center(child: CircularProgressIndicator()))
                : Image.memory(s.data!, gaplessPlayback: true),
          );

    return PopScope(
      canPop: widget.moi || !_daDoi,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        final luu = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Lưu thay đổi?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bỏ')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Lưu')),
            ],
          ),
        );
        if (luu == true) {
          await _luu();
        } else if (context.mounted) {
          Navigator.pop(context, false);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.moi ? 'Kết quả vừa chấm' : 'SBD ${tl.soBaoDanh}'),
          actions: [
            if (!widget.moi)
              IconButton(
                tooltip: 'Xóa bài',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await Kho.i.xoaBai(widget.bai);
                  if (context.mounted) Navigator.pop(context, false);
                },
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
          children: [
            // --- điểm
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _oSua('SBD', tl.soBaoDanh, 8, (v) => _doi(() => tl.soBaoDanh = v)),
                      _oSua('Mã đề', tl.maDe, 4, (v) => _doi(() => tl.maDe = v)),
                    ]),
                  ),
                  Column(children: [
                    Text(c == null ? '—' : c.tong.toString(),
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
                    Text(c == null ? 'chưa có đáp án\nmã đề ${tl.maDe}' : 'I: ${c.d1} · II: ${c.d2} · III: ${c.d3}',
                        textAlign: TextAlign.center),
                  ]),
                ]),
              ),
            ),
            if (widget.bai.canhBao.isNotEmpty || ngoaiDe.isNotEmpty)
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Cần xem lại', style: TextStyle(fontWeight: FontWeight.bold)),
                    for (final w in widget.bai.canhBao) Text('• $w'),
                    if (ngoaiDe.isNotEmpty) Text('• Tô vào câu ngoài đề: ${ngoaiDe.join(', ')}'),
                    const SizedBox(height: 4),
                    const Text('Đối chiếu với ảnh bên dưới và sửa ở phần "Câu trả lời" nếu cần.',
                        style: TextStyle(fontSize: 12)),
                  ]),
                ),
              ),
            // --- ảnh đã khoanh
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: InteractiveViewer(
                maxScale: 6,
                child: CustomPaint(
                  foregroundPainter: _VeKhoanh(c?.khoanh ?? {}, widget.bai.daTo),
                  child: anh,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text('Xanh lá: đúng · Đỏ: sai · Xanh dương: đáp án đúng bị bỏ sót · Chụm 2 ngón để phóng to',
                  style: TextStyle(fontSize: 12)),
            ),
            // --- câu trả lời (sửa được)
            Text('Câu trả lời (chạm để sửa)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < mon.p1; i++)
                _chip('${i + 1}: ${tl.p1[i].isEmpty ? '–' : tl.p1[i]}', c?.dungTungCau[i], () => _suaP1(i)),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < mon.p2; i++)
                _chip('II.${i + 1}: ${tl.p2[i]}', c?.dungTungCau[mon.p1 + i], () => _suaP2(i)),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < mon.p3; i++)
                _chip('III.${i + 1}: ${tl.p3[i].isEmpty ? '–' : tl.p3[i]}', c?.dungTungCau[mon.p1 + mon.p2 + i],
                    () => _suaP3(i)),
            ]),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              if (widget.moi)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Chụp lại'),
                  ),
                ),
              if (widget.moi) const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: (widget.moi || _daDoi) ? _luu : null,
                  icon: const Icon(Icons.check),
                  label: Text(widget.moi ? 'Lưu bài' : 'Lưu thay đổi'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _oSua(String nhan, String v, int dai, ValueChanged<String> doi) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: InkWell(
          onTap: () async {
            final c = TextEditingController(text: v);
            final s = await showDialog<String>(
              context: context,
              builder: (d) => AlertDialog(
                title: Text('Sửa $nhan'),
                content: TextField(
                    controller: c, autofocus: true, maxLength: dai, keyboardType: TextInputType.number),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d), child: const Text('Hủy')),
                  FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('OK')),
                ],
              ),
            );
            if (s != null && s.isNotEmpty) doi(s);
          },
          child: Text('$nhan: $v  ✎',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: v.contains('?') || v.contains('*') ? Colors.red : null)),
        ),
      );

  Widget _chip(String s, bool? dung, VoidCallback onTap) => ActionChip(
        label: Text(s),
        backgroundColor: dung == null ? null : (dung ? Colors.green.shade50 : Colors.red.shade50),
        side: BorderSide(color: dung == null ? Colors.grey : (dung ? Colors.green : Colors.red)),
        onPressed: onTap,
      );

  Future<String?> _chon(String tieuDe, List<String> lua) => showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tieuDe, style: Theme.of(c).textTheme.titleMedium),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final l in lua) FilledButton.tonal(onPressed: () => Navigator.pop(c, l), child: Text(l)),
              ]),
            ]),
          ),
        ),
      );

  Future<void> _suaP1(int i) async {
    final v = await _chon('Câu ${i + 1}', ['A', 'B', 'C', 'D', 'Trống']);
    if (v != null) _doi(() => tl.p1[i] = v == 'Trống' ? '' : v);
  }

  Future<void> _suaP2(int i) async {
    final s = tl.p2[i].padRight(4, '_').split('');
    for (var j = 0; j < 4; j++) {
      final v = await _chon('Câu II.${i + 1} – ý ${'abcd'[j]}  (hiện: ${s[j]})', ['Đ', 'S', 'Trống']);
      if (v == null) return;
      s[j] = v == 'Trống' ? '_' : v;
    }
    _doi(() => tl.p2[i] = s.join());
  }

  Future<void> _suaP3(int i) async {
    final c = TextEditingController(text: tl.p3[i] == 'X' ? '' : tl.p3[i]);
    final s = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Câu III.${i + 1}'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 4,
          keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim().replaceAll('.', ',')), child: const Text('OK')),
        ],
      ),
    );
    if (s != null) _doi(() => tl.p3[i] = s);
  }
}

/// Vẽ vòng khoanh lên ảnh phiếu đã nắn (ảnh 5 px/mm, co giãn theo kích thước hiển thị).
class _VeKhoanh extends CustomPainter {
  final Map<String, MauKhoanh> khoanh;
  final List<String> daTo;
  _VeKhoanh(this.khoanh, this.daTo);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / _mau.rong;
    final r = _mau.banKinh * k * 1.25;
    final but = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math2(1.2, k * 0.35);
    void ve(String key, Color c) {
      final p = _toaDo[key];
      if (p == null) return;
      canvas.drawCircle(Offset(p.x * k, p.y * k), r, but..color = c);
    }

    // SBD, mã đề: khoanh xanh xám các ô đã đọc
    for (final key in daTo) {
      if (key.startsWith('sbd') || key.startsWith('md')) ve(key, Colors.teal);
    }
    khoanh.forEach((key, m) => ve(
        key,
        switch (m) {
          MauKhoanh.dung => Colors.green.shade700,
          MauKhoanh.sai => Colors.red,
          MauKhoanh.boSot => Colors.blue,
        }));
  }

  static double math2(double a, double b) => a > b ? a : b;

  @override
  bool shouldRepaint(_VeKhoanh old) => old.khoanh != khoanh || old.daTo != daTo;
}
