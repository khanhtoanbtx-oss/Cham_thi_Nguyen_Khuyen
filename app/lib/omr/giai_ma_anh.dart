import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'anh_xam.dart';

/// Giải mã JPEG/PNG -> ảnh xám (đã xoay theo EXIF), thu nhỏ sớm để tiết kiệm bộ nhớ.
AnhXam anhXamTuBytes(Uint8List bytes, {int canhMax = 2400}) {
  var a = img.decodeImage(bytes);
  if (a == null) throw ArgumentError('Không đọc được ảnh');
  a = img.bakeOrientation(a);
  final dai = a.width > a.height ? a.width : a.height;
  if (dai > canhMax * 1.5) {
    a = img.copyResize(a,
        width: a.width >= a.height ? canhMax : null,
        height: a.height > a.width ? canhMax : null,
        interpolation: img.Interpolation.average);
  }
  final rgb = a.getBytes(order: img.ChannelOrder.rgb);
  final n = a.width * a.height;
  final g = Uint8List(n);
  for (var i = 0, j = 0; i < n; i++, j += 3) {
    g[i] = (rgb[j] * 77 + rgb[j + 1] * 150 + rgb[j + 2] * 29) >> 8;
  }
  return AnhXam(a.width, a.height, g);
}

/// Mã hóa ảnh xám thành JPEG để lưu/hiển thị.
Uint8List jpegTuAnhXam(AnhXam a, {int chatLuong = 80}) {
  // nhân 3 kênh (một số bộ giải mã hiển thị JPEG 1 kênh sai màu)
  final rgb = Uint8List(a.w * a.h * 3);
  for (var i = 0, j = 0; i < a.px.length; i++, j += 3) {
    rgb[j] = rgb[j + 1] = rgb[j + 2] = a.px[i];
  }
  final im = img.Image.fromBytes(width: a.w, height: a.h, bytes: rgb.buffer, numChannels: 3);
  return Uint8List.fromList(img.encodeJpg(im, quality: chatLuong));
}
