import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';

import '../cham/cham_diem.dart';
import 'kho.dart';

/// Đọc file Excel đáp án (cùng định dạng với bản Python):
/// hàng 1 là tiêu đề "Mã đề | I.1.. | II.1.. | III.1..", mỗi hàng sau là một mã đề.
Map<String, DapAn> docDapAnExcel(Uint8List bytes, MonThi mon) {
  final ex = moExcel(bytes);
  final bang = ex.tables['Đáp án'] ?? ex.tables.values.first;
  if (bang.maxRows < 2) throw const FormatException('File không có dữ liệu');
  String o(Data? d) {
    final v = d?.value;
    if (v == null) return '';
    if (v is IntCellValue) return v.value.toString();
    if (v is DoubleCellValue) {
      final x = v.value;
      return x == x.roundToDouble() ? x.toInt().toString() : x.toString().replaceAll('.', ',');
    }
    return v.toString().trim();
  }

  final tieuDe = [for (final d in bang.rows.first) o(d)];
  final thieu = mon.tenCot.where((c) => !tieuDe.contains(c)).toList();
  if (thieu.isNotEmpty) throw FormatException('Thiếu cột: ${thieu.join(', ')}');
  final kq = <String, DapAn>{};
  for (final hang in bang.rows.skip(1)) {
    if (hang.isEmpty) continue;
    final ma = o(hang[0]).split('.').first;
    if (ma.isEmpty) continue;
    String cot(String ten) {
      final i = tieuDe.indexOf(ten);
      return i < hang.length ? o(hang[i]) : '';
    }

    kq[ma.padLeft(4, '0')] = DapAn(
      [for (var i = 1; i <= mon.p1; i++) cot('I.$i').toUpperCase()],
      [for (var i = 1; i <= mon.p2; i++) cot('II.$i').toUpperCase().replaceAll('D', 'Đ')],
      [for (var i = 1; i <= mon.p3; i++) cot('III.$i')],
    );
  }
  return kq;
}

/// File Excel đáp án mẫu (trống) để giáo viên điền.
Uint8List mauDapAnExcel(MonThi mon, List<String> maDe) {
  final ex = Excel.createExcel();
  final s = ex['Đáp án'];
  ex.setDefaultSheet('Đáp án');
  ex.delete('Sheet1');
  s.appendRow([TextCellValue('Mã đề'), for (final c in mon.tenCot) TextCellValue(c)]);
  for (final m in maDe) {
    s.appendRow([TextCellValue(m)]);
  }
  return Uint8List.fromList(ex.encode()!);
}

/// Xuất kết quả chấm: sheet "Kết quả" và "Chi tiết" (như bản Python).
Uint8List xuatKetQua(KyThi k, MonThi mon, List<BaiLam> bai) {
  final ex = Excel.createExcel();
  final kq = ex['Kết quả'];
  final ct = ex['Chi tiết'];
  ex.setDefaultSheet('Kết quả');
  ex.delete('Sheet1');
  final dam = CellStyle(bold: true);
  final xanh = CellStyle(backgroundColorHex: ExcelColor.fromHexString('#C6EFCE'));
  final doo = CellStyle(backgroundColorHex: ExcelColor.fromHexString('#FFC7CE'));
  final vang = CellStyle(backgroundColorHex: ExcelColor.fromHexString('#FFEB9C'));

  kq.appendRow([
    for (final t in ['STT', 'Số báo danh', 'Mã đề', 'Phần I', 'Phần II', 'Phần III', 'Tổng điểm', 'Cần xem lại', 'Ghi chú'])
      TextCellValue(t)
  ]);
  ct.appendRow([TextCellValue('Số báo danh'), TextCellValue('Mã đề'), for (final c in mon.tenCot) TextCellValue(c)]);
  for (var c = 0; c < 9; c++) {
    kq.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle = dam;
  }

  final ds = [...bai]..sort((a, b) => a.traLoi.soBaoDanh.compareTo(b.traLoi.soBaoDanh));
  for (var n = 0; n < ds.length; n++) {
    final b = ds[n];
    final da = k.dapAn[b.traLoi.maDe];
    final ghiChu = [
      if (da == null) 'Không có đáp án mã đề ${b.traLoi.maDe}',
      if (b.daSua) 'Đã sửa tay',
      ...b.canhBao,
      if (cauNgoaiDe(b.traLoi, mon).isNotEmpty) 'Tô vào câu ngoài đề: ${cauNgoaiDe(b.traLoi, mon).join(', ')}',
    ];
    final xemLai = da == null || (b.canhBao.isNotEmpty && !b.daSua);
    final r = n + 1;
    if (da == null) {
      kq.appendRow([IntCellValue(r), TextCellValue(b.traLoi.soBaoDanh), TextCellValue(b.traLoi.maDe),
        null, null, null, null, TextCellValue('CÓ'), TextCellValue(ghiChu.join('; '))]);
    } else {
      final c = cham(b.traLoi, mon, da, daTo: b.daTo);
      kq.appendRow([
        IntCellValue(r), TextCellValue(b.traLoi.soBaoDanh), TextCellValue(b.traLoi.maDe),
        DoubleCellValue(c.d1), DoubleCellValue(c.d2), DoubleCellValue(c.d3), DoubleCellValue(c.tong),
        TextCellValue(xemLai ? 'CÓ' : ''), TextCellValue(ghiChu.join('; ')),
      ]);
      final tl = b.traLoi;
      ct.appendRow([
        TextCellValue(tl.soBaoDanh), TextCellValue(tl.maDe),
        for (var i = 0; i < mon.p1; i++) TextCellValue(i < tl.p1.length ? tl.p1[i] : ''),
        for (var i = 0; i < mon.p2; i++) TextCellValue(i < tl.p2.length ? tl.p2[i] : ''),
        for (var i = 0; i < mon.p3; i++) TextCellValue(i < tl.p3.length ? tl.p3[i] : ''),
      ]);
      final hang = ct.maxRows - 1;
      for (var j = 0; j < c.dungTungCau.length; j++) {
        ct.cell(CellIndex.indexByColumnRow(columnIndex: 2 + j, rowIndex: hang)).cellStyle =
            c.dungTungCau[j] ? xanh : doo;
      }
    }
    if (xemLai) {
      for (var col = 0; col < 9; col++) {
        kq.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: r)).cellStyle = da == null ? doo : vang;
      }
    }
  }
  kq.setColumnWidth(1, 14);
  kq.setColumnWidth(8, 60);
  return Uint8List.fromList(ex.encode()!);
}

/// Mở file Excel do phần mềm bất kỳ tạo ra (Excel, Google Sheets, openpyxl...).
Excel moExcel(Uint8List bytes) => Excel.decodeBytes(_chuanHoaXlsx(bytes));

/// Sửa 2 điểm thư viện excel không đọc được:
///  - đường dẫn tuyệt đối "/xl/..." trong file quan hệ (openpyxl, một số công cụ trực tuyến);
///  - ô chuỗi inline rỗng `<c t="inlineStr"></c>`.
Uint8List _chuanHoaXlsx(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  final oRong = RegExp(r'<c ([^>]*?)\s*t="inlineStr"\s*([^>]*?)(?:/>|>\s*</c>)');
  var sua = false;
  final moi = Archive();
  for (final f in zip.files) {
    final laXml = f.isFile && (f.name.endsWith('.rels') || f.name.startsWith('xl/worksheets/'));
    if (laXml) {
      final s = utf8.decode(f.content);
      final s2 = s
          .replaceAll('Target="/xl/', 'Target="')
          .replaceAllMapped(oRong, (m) => '<c ${m[1]} ${m[2]}/>'.replaceAll(RegExp(r'\s+/>'), '/>'));
      if (s2 != s) {
        final b = utf8.encode(s2);
        moi.addFile(ArchiveFile(f.name, b.length, b));
        sua = true;
        continue;
      }
    }
    moi.addFile(f);
  }
  return sua ? Uint8List.fromList(ZipEncoder().encode(moi)!) : bytes;
}

const _coDau = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
const _khongDau = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

/// Tên file an toàn cho mọi trình duyệt/hệ điều hành: bỏ dấu, chỉ giữ chữ, số, gạch dưới.
String tenFileAnToan(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final thuong = ch.toLowerCase();
    final i = _coDau.indexOf(thuong);
    if (i >= 0) {
      b.write(ch == thuong ? _khongDau[i] : _khongDau[i].toUpperCase());
    } else if (RegExp(r'[A-Za-z0-9]').hasMatch(ch)) {
      b.write(ch);
    } else {
      b.write('_');
    }
  }
  return b.toString().replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_|_$'), '');
}
