import 'package:material_ui/material_ui.dart';

import '../du_lieu/kho.dart';
import 'man_hinh_ky_thi.dart';

/// Danh sách các kỳ thi / bài kiểm tra.
class ManHinhChinh extends StatelessWidget {
  const ManHinhChinh({super.key});

  @override
  Widget build(BuildContext context) {
    final kho = Kho.i;
    return Scaffold(
      appBar: AppBar(title: const Text('Chấm thi trắc nghiệm')),
      body: ListenableBuilder(
        listenable: kho,
        builder: (context, _) {
          if (kho.kyThi.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('Chưa có kỳ thi nào.\nBấm "Tạo kỳ thi" để bắt đầu.', textAlign: TextAlign.center),
              ),
            );
          }
          final ds = [...kho.kyThi]..sort((a, b) => b.ngayTao.compareTo(a.ngayTao));
          return ListView.separated(
            itemCount: ds.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final k = ds[i];
              final mon = kho.monThi[k.maMon];
              final soBai = kho.baiLam(k.id).length;
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.assignment_outlined)),
                title: Text(k.ten),
                subtitle: Text('${mon?.ten ?? k.maMon} · ${k.dapAn.length} mã đề · $soBai bài đã chấm'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ManHinhKyThi(kyThi: k))),
                onLongPress: () => _xoa(context, k),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _taoKyThi(context),
        icon: const Icon(Icons.add),
        label: const Text('Tạo kỳ thi'),
      ),
    );
  }

  Future<void> _xoa(BuildContext context, KyThi k) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xóa kỳ thi?'),
        content: Text('Xóa "${k.ten}" cùng toàn bộ đáp án và bài đã chấm. Không thể hoàn tác.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok == true) await Kho.i.xoaKyThi(k);
  }

  Future<void> _taoKyThi(BuildContext context) async {
    final kho = Kho.i;
    final ten = TextEditingController();
    var mon = kho.monThi.keys.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: const Text('Tạo kỳ thi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ten,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Tên kỳ thi', hintText: 'VD: Thi thử lần 1 – 12A1'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: mon,
                decoration: const InputDecoration(labelText: 'Môn thi'),
                items: [
                  for (final m in kho.monThi.values)
                    DropdownMenuItem(
                        value: m.ma,
                        child: Text('${m.ten}  (${m.p1}${m.p2 > 0 ? '/${m.p2}' : ''}${m.p3 > 0 ? '/${m.p3}' : ''} câu)')),
                ],
                onChanged: (v) => setState(() => mon = v!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Tạo')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final k = KyThi(kho.taoId(), ten.text.trim().isEmpty ? 'Kỳ thi mới' : ten.text.trim(), mon, DateTime.now(), {});
    kho.kyThi.add(k);
    await kho.luuKyThi();
    if (context.mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ManHinhKyThi(kyThi: k, moTabDapAn: true)));
    }
  }
}
