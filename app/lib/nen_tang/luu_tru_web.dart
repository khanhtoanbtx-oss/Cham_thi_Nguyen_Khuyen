import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';

import 'luu_tru.dart';

const _bang = 'du_lieu';

Future<LuuTru> moLuuTru(String? _) async {
  final db = await idbFactoryBrowser.open('cham_thi_nk', version: 1,
      onUpgradeNeeded: (e) => e.database.createObjectStore(_bang));
  return _LuuTruIdb(db);
}

class _LuuTruIdb implements LuuTru {
  final Database db;
  _LuuTruIdb(this.db);

  Future<Object?> _doc(String k) async {
    final t = db.transaction(_bang, idbModeReadOnly);
    final v = await t.objectStore(_bang).getObject(k);
    await t.completed;
    return v;
  }

  Future<void> _ghi(String k, Object v) async {
    final t = db.transaction(_bang, idbModeReadWrite);
    await t.objectStore(_bang).put(v, k);
    await t.completed;
  }

  @override
  Future<String?> docChu(String k) async => (await _doc(k)) as String?;
  @override
  Future<void> ghiChu(String k, String v) => _ghi(k, v);
  @override
  Future<Uint8List?> docBytes(String k) async {
    final v = await _doc(k);
    if (v == null) return null;
    if (v is Uint8List) return v;
    return Uint8List.fromList((v as List).cast<int>());
  }

  @override
  Future<void> ghiBytes(String k, Uint8List v) => _ghi(k, v);
  @override
  Future<void> xoa(String k) async {
    final t = db.transaction(_bang, idbModeReadWrite);
    await t.objectStore(_bang).delete(k);
    await t.completed;
  }
}
