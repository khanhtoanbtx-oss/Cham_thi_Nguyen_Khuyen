import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'luu_tru.dart';

Future<LuuTru> moLuuTru(String? thuMuc) async {
  final goc = Directory('${thuMuc ?? (await getApplicationDocumentsDirectory()).path}/cham_thi');
  await Directory('${goc.path}/anh').create(recursive: true);
  return _LuuTruFile(goc.path);
}

class _LuuTruFile implements LuuTru {
  final String goc;
  _LuuTruFile(this.goc);
  File _f(String k) => File('$goc/$k');

  @override
  Future<String?> docChu(String k) async => await _f(k).exists() ? _f(k).readAsString() : null;
  @override
  Future<void> ghiChu(String k, String v) => _f(k).writeAsString(v);
  @override
  Future<Uint8List?> docBytes(String k) async => await _f(k).exists() ? _f(k).readAsBytes() : null;
  @override
  Future<void> ghiBytes(String k, Uint8List v) => _f(k).writeAsBytes(v);
  @override
  Future<void> xoa(String k) async {
    if (await _f(k).exists()) await _f(k).delete();
  }
}
