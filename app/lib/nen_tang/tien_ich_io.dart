import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../omr/anh_xam.dart';

const laWeb = false;

/// Gửi file (Excel) qua Zalo, email, Drive... bằng bảng chia sẻ của hệ điều hành.
Future<void> chiaSeFile(String ten, Uint8List bytes, String moTa) async {
  final d = await getTemporaryDirectory();
  final f = await File('${d.path}/$ten').writeAsBytes(bytes);
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: moTa));
}

/// Chỉ dùng trên web (mở camera gốc của máy). Trên điện thoại dùng màn hình quét riêng.
Future<Uint8List?> chupAnhCamera() async => null;

/// Giải mã ảnh nhanh bằng trình duyệt – trên điện thoại trả về null (dùng bản Dart).
Future<AnhXam?> giaiMaNhanh(Uint8List bytes, int canhMax) async => null;

/// Chọn file: trả về danh sách (tên, nội dung). [anh] = chỉ ảnh, ngược lại là file Excel.
Future<List<(String, Uint8List)>> chonFile({required bool anh, bool nhieu = false}) async {
  final ds = nhieu || anh
      ? await FilePicker.pickFiles(
          type: anh ? FileType.image : FileType.custom, allowedExtensions: anh ? null : ['xlsx'])
      : [?await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['xlsx'])];
  return [for (final f in ds) (f.name, await f.readAsBytes())];
}
