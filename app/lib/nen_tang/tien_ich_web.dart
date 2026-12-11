import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../omr/anh_xam.dart';

const laWeb = true;

/// Trình duyệt: tải file về máy (iPhone: lưu vào ứng dụng Tệp, sau đó chia sẻ được).
Future<void> chiaSeFile(String ten, Uint8List bytes, String moTa) async {
  final blob = web.Blob([bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..setAttribute('download', ten)
    ..style.display = 'none';
  web.document.body!.append(a);
  a.click();
  a.remove();
  Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
}

/// Mở ô chọn file của trình duyệt. [camera] = mở thẳng camera sau của máy (iPhone/Android).
Future<List<(String, Uint8List)>> _chon({required String accept, bool nhieu = false, bool camera = false}) {
  final c = Completer<List<(String, Uint8List)>>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept
    ..multiple = nhieu
    ..style.display = 'none';
  if (camera) input.setAttribute('capture', 'environment');
  web.document.body!.append(input);
  void xong(List<(String, Uint8List)> v) {
    if (!c.isCompleted) c.complete(v);
    input.remove();
  }

  input.onchange = ((web.Event _) async {
    final out = <(String, Uint8List)>[];
    final fs = input.files;
    for (var i = 0; i < (fs?.length ?? 0); i++) {
      final f = fs!.item(i)!;
      final buf = await f.arrayBuffer().toDart;
      out.add((f.name, buf.toDart.asUint8List()));
    }
    xong(out);
  }).toJS;
  input.oncancel = ((web.Event _) => xong(const [])).toJS;
  input.click();
  return c.future;
}

Future<List<(String, Uint8List)>> chonFile({required bool anh, bool nhieu = false}) => _chon(
    accept: anh ? 'image/*' : '.xlsx,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    nhieu: nhieu);

/// Mở thẳng camera sau của máy, trả về ảnh JPEG.
Future<Uint8List?> chupAnhCamera() async {
  final ds = await _chon(accept: 'image/*', camera: true);
  return ds.isEmpty ? null : ds.first.$2;
}

/// Giải mã ảnh bằng trình duyệt (nhanh, tự xoay theo EXIF), thu nhỏ còn cạnh dài <= canhMax.
Future<AnhXam?> giaiMaNhanh(Uint8List bytes, int canhMax) async {
  try {
    final blob = web.Blob([bytes.toJS].toJS);
    final bmp = await web.window.createImageBitmap(blob).toDart;
    final s = math.min(1.0, canhMax / math.max(bmp.width, bmp.height));
    final w = (bmp.width * s).round(), h = (bmp.height * s).round();
    final cv = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = cv.getContext('2d') as web.CanvasRenderingContext2D;
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(bmp, 0, 0, w.toDouble(), h.toDouble());
    bmp.close();
    final rgba = ctx.getImageData(0, 0, w, h).data.toDart;
    final g = Uint8List(w * h);
    for (var i = 0, j = 0; i < g.length; i++, j += 4) {
      g[i] = (rgba[j] * 77 + rgba[j + 1] * 150 + rgba[j + 2] * 29) >> 8;
    }
    return AnhXam(w, h, g);
  } catch (_) {
    return null;
  }
}
