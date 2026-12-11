import 'dart:typed_data';

import 'luu_tru_io.dart' if (dart.library.js_interop) 'luu_tru_web.dart' as nt;

/// Kho khóa–giá trị đơn giản: file trên điện thoại, IndexedDB trên trình duyệt.
abstract class LuuTru {
  Future<String?> docChu(String khoa);
  Future<void> ghiChu(String khoa, String giaTri);
  Future<Uint8List?> docBytes(String khoa);
  Future<void> ghiBytes(String khoa, Uint8List giaTri);
  Future<void> xoa(String khoa);

  /// [thuMuc]: chỉ dùng khi kiểm thử trên máy tính.
  static Future<LuuTru> mo({String? thuMuc}) => nt.moLuuTru(thuMuc);
}
