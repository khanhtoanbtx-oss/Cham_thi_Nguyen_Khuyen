import 'package:material_ui/material_ui.dart';

import '../cham/cham_diem.dart';
import '../du_lieu/kho.dart';

/// Nhập / sửa đáp án một mã đề.
class ManHinhDapAn extends StatefulWidget {
  final KyThi kyThi;
  final String maDe;
  const ManHinhDapAn({super.key, required this.kyThi, required this.maDe});

  @override
  State<ManHinhDapAn> createState() => _ManHinhDapAnState();
}

class _ManHinhDapAnState extends State<ManHinhDapAn> {
  late final MonThi mon = Kho.i.monThi[widget.kyThi.maMon]!;
  late final DapAn da = widget.kyThi.dapAn[widget.maDe]!..khop(mon);
  late final List<TextEditingController> p3 = [for (final s in da.p3) TextEditingController(text: s)];

  Future<void> _luu() async {
    for (var i = 0; i < p3.length; i++) {
      da.p3[i] = p3[i].text.trim().replaceAll('.', ',');
    }
    await Kho.i.luuKyThi();
  }

  Future<void> _nhapNhanh() async {
    final c1 = TextEditingController(text: da.p1.join());
    final c2 = TextEditingController(text: da.p2.join(' '));
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Nhập nhanh'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (mon.p1 > 0)
            TextField(
              controller: c1,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: 'Phần I (${mon.p1} kí tự)', hintText: 'VD: ABCDDCBA...'),
            ),
          if (mon.p2 > 0)
            TextField(
              controller: c2,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                  labelText: 'Phần II (${mon.p2} nhóm 4 kí tự Đ/S)', hintText: 'VD: ĐSĐS SSĐĐ ...  (gõ D thay Đ)'),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Điền')),
        ],
      ),
    );
    if (ok != true) return;
    final s1 = c1.text.toUpperCase().replaceAll(RegExp(r'[^ABCD]'), '');
    for (var i = 0; i < mon.p1 && i < s1.length; i++) {
      da.p1[i] = s1[i];
    }
    final s2 = c2.text.toUpperCase().replaceAll('D', 'Đ').replaceAll(RegExp(r'[^ĐS]'), '');
    for (var i = 0; i < mon.p2 && (i + 1) * 4 <= s2.length; i++) {
      da.p2[i] = s2.substring(i * 4, i * 4 + 4);
    }
    setState(() {});
    await _luu();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (_, _) => _luu(),
      child: Scaffold(
        appBar: AppBar(
          title: Text('Đáp án mã đề ${widget.maDe}'),
          actions: [
            IconButton(tooltip: 'Nhập nhanh', icon: const Icon(Icons.bolt), onPressed: _nhapNhanh),
            IconButton(
              tooltip: 'Xóa mã đề',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                widget.kyThi.dapAn.remove(widget.maDe);
                await Kho.i.luuKyThi();
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 48),
          children: [
            if (mon.p1 > 0) ...[
              _tieuDe('Phần I – chọn A, B, C, D'),
              for (var i = 0; i < mon.p1; i++)
                Row(children: [
                  SizedBox(width: 36, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.bold))),
                  for (final ch in 'ABCD'.split(''))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(ch),
                        selected: da.p1[i] == ch,
                        onSelected: (_) => setState(() => da.p1[i] = ch),
                      ),
                    ),
                ]),
            ],
            if (mon.p2 > 0) ...[
              _tieuDe('Phần II – Đúng/Sai từng ý'),
              for (var i = 0; i < mon.p2; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    SizedBox(width: 36, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.bold))),
                    for (var j = 0; j < 4; j++)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _nutDS('abcd'[j], da.p2[i].padRight(4, '_')[j], (v) {
                          final s = da.p2[i].padRight(4, '_').split('');
                          s[j] = v;
                          setState(() => da.p2[i] = s.join());
                        }),
                      ),
                  ]),
                ),
            ],
            if (mon.p3 > 0) ...[
              _tieuDe('Phần III – đáp số (VD: -1,5)'),
              for (var i = 0; i < mon.p3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    SizedBox(width: 36, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.bold))),
                    SizedBox(
                      width: 140,
                      child: TextField(
                        controller: p3[i],
                        maxLength: 4,
                        keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                        decoration: const InputDecoration(isDense: true, counterText: '', border: OutlineInputBorder()),
                      ),
                    ),
                  ]),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tieuDe(String s) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(s, style: Theme.of(context).textTheme.titleMedium),
      );

  /// Nút một ý: chạm để đổi Đ -> S -> Đ.
  Widget _nutDS(String y, String v, ValueChanged<String> doi) {
    final mau = v == 'Đ' ? Colors.green : (v == 'S' ? Colors.red : Colors.grey);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(60, 36),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        side: BorderSide(color: mau),
      ),
      onPressed: () => doi(v == 'Đ' ? 'S' : 'Đ'),
      child: Text('$y) ${v == '_' ? '?' : v}', style: TextStyle(color: mau, fontWeight: FontWeight.bold)),
    );
  }
}
