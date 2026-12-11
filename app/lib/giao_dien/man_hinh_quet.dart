import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../du_lieu/kho.dart';
import '../du_lieu/xu_ly.dart';
import '../omr/anh_xam.dart';
import '../omr/doc_phieu.dart';
import '../omr/hinh_hoc.dart';
import 'man_hinh_ket_qua.dart';

/// Màn hình chụp: dò 4 ô vuông góc trên khung hình, giữ yên đủ lâu thì tự chụp và chấm.
class ManHinhQuet extends StatefulWidget {
  final KyThi kyThi;
  const ManHinhQuet({super.key, required this.kyThi});

  @override
  State<ManHinhQuet> createState() => _ManHinhQuetState();
}

class _ManHinhQuetState extends State<ManHinhQuet> with WidgetsBindingObserver {
  static const _soKhungOnDinh = 8;
  static const _canhDo = 480; // cạnh dài khung hình khi dò góc

  CameraController? _cam;
  String? _loiCam;
  bool _dangXuLy = false, _dangDo = false, _tuDong = true, _den = false;
  int _onDinh = 0;
  List<Diem>? _gocTruoc;
  String _trangThai = 'Đưa cả phiếu vào khung hình';
  int _soDaCham = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _moCam();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cam?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final c = _cam;
    if (c == null || !c.value.isInitialized) return;
    if (s == AppLifecycleState.inactive) {
      _cam = null;
      c.dispose();
    } else if (s == AppLifecycleState.resumed) {
      _moCam();
    }
  }

  Future<void> _moCam() async {
    try {
      final ds = await availableCameras();
      final sau = ds.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => ds.first);
      final c = CameraController(
        sau,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420,
      );
      await c.initialize();
      await c.setFlashMode(FlashMode.off);
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _cam = c);
      await _batDauDo();
    } on CameraException catch (e) {
      setState(() => _loiCam = e.code == 'CameraAccessDenied'
          ? 'Ứng dụng chưa được cấp quyền camera. Hãy bật quyền trong Cài đặt.'
          : 'Không mở được camera: ${e.description}');
    }
  }

  Future<void> _batDauDo() async {
    final c = _cam;
    if (c == null || c.value.isStreamingImages) return;
    _onDinh = 0;
    _gocTruoc = null;
    await c.startImageStream(_khungHinh);
  }

  /// Lấy ảnh xám nhỏ từ khung hình camera (Y của YUV trên Android, kênh G của BGRA trên iOS).
  AnhXam _anhNho(CameraImage im) {
    final p = im.planes.first;
    final w = im.width, h = im.height;
    final buoc = math.max(1, (math.max(w, h) / _canhDo).floor());
    final nw = w ~/ buoc, nh = h ~/ buoc;
    final out = Uint8List(nw * nh);
    final bgra = im.format.group == ImageFormatGroup.bgra8888;
    final bpp = bgra ? 4 : (p.bytesPerPixel ?? 1);
    for (var y = 0; y < nh; y++) {
      final hang = y * buoc * p.bytesPerRow;
      for (var x = 0; x < nw; x++) {
        out[y * nw + x] = p.bytes[hang + x * buoc * bpp + (bgra ? 1 : 0)];
      }
    }
    return AnhXam(nw, nh, out);
  }

  void _khungHinh(CameraImage im) {
    if (_dangDo || _dangXuLy) return;
    _dangDo = true;
    try {
      final a = _anhNho(im);
      final q = timGocNhanh(a);
      var tt = 'Đưa cả phiếu vào khung hình (thấy đủ 4 ô vuông đen ở góc)';
      if (q == null) {
        _onDinh = 0;
      } else {
        final dt = _dienTich(q) / (a.w * a.h);
        if (dt < 0.2) {
          tt = 'Đưa máy lại gần phiếu hơn';
          _onDinh = 0;
        } else {
          final dich = _gocTruoc == null
              ? double.infinity
              : [for (var i = 0; i < 4; i++) q[i].kc(_gocTruoc![i])].reduce(math.max) / math.max(a.w, a.h);
          _onDinh = dich < 0.015 ? _onDinh + 1 : 1;
          tt = _tuDong ? 'Giữ yên máy...' : 'Đã thấy phiếu – bấm nút chụp';
        }
      }
      _gocTruoc = q;
      if (mounted && (tt != _trangThai || q != null)) setState(() => _trangThai = tt);
      if (_tuDong && _onDinh >= _soKhungOnDinh) _chup();
    } finally {
      _dangDo = false;
    }
  }

  double _dienTich(List<Diem> q) {
    var s = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = q[i], b = q[(i + 1) % 4];
      s += a.x * b.y - b.x * a.y;
    }
    return s.abs() / 2;
  }

  Future<void> _chup() async {
    final c = _cam;
    if (c == null || _dangXuLy) return;
    setState(() {
      _dangXuLy = true;
      _trangThai = 'Đang chấm...';
    });
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
      final f = await c.takePicture();
      final kq = await xuLyAnh(await f.readAsBytes(), Kho.i.mauPhieuJson);
      File(f.path).delete().ignore();
      if (!mounted) return;
      if (kq.loi != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${kq.loi}. Hãy chụp lại.')));
      } else {
        final bai = BaiLam(
            Kho.i.taoId(), widget.kyThi.id, kq.traLoi!, kq.daTo, kq.canhBao, kq.nguong, DateTime.now());
        final daLuu = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              builder: (_) => ManHinhKetQua(kyThi: widget.kyThi, bai: bai, moi: true, anhMoi: kq.anhJpg)),
        );
        if (daLuu == true) _soDaCham++;
      }
    } on CameraException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi camera: ${e.description}')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _dangXuLy = false;
          _trangThai = 'Đưa phiếu tiếp theo vào khung hình';
        });
        // chờ một chút để giáo viên kịp đổi phiếu
        await Future.delayed(const Duration(milliseconds: 600));
        if (mounted) await _batDauDo();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _cam;
    final tienDo = (_onDinh / _soKhungOnDinh).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Chấm bài · đã lưu $_soDaCham'),
        actions: [
          IconButton(
            tooltip: 'Đèn',
            icon: Icon(_den ? Icons.flash_on : Icons.flash_off),
            onPressed: c == null
                ? null
                : () async {
                    _den = !_den;
                    await c.setFlashMode(_den ? FlashMode.torch : FlashMode.off);
                    setState(() {});
                  },
          ),
          Row(children: [
            const Text('Tự chụp', style: TextStyle(color: Colors.white)),
            Switch(value: _tuDong, onChanged: (v) => setState(() => _tuDong = v)),
          ]),
        ],
      ),
      body: _loiCam != null
          ? Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_loiCam!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center)))
          : (c == null || !c.value.isInitialized)
              ? const Center(child: CircularProgressIndicator())
              : Stack(fit: StackFit.expand, children: [
                  Center(child: CameraPreview(c)),
                  // khung hướng dẫn tỉ lệ A4
                  Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.86,
                      child: AspectRatio(
                        aspectRatio: 210 / 297,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: _onDinh > 0 ? Colors.greenAccent : Colors.white70,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 120,
                    child: Column(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                        child: Text(_trangThai, style: const TextStyle(color: Colors.white, fontSize: 15)),
                      ),
                      if (_tuDong && _onDinh > 0 && !_dangXuLy)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: SizedBox(width: 160, child: LinearProgressIndicator(value: tienDo)),
                        ),
                    ]),
                  ),
                  if (_dangXuLy) const Center(child: CircularProgressIndicator()),
                ]),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.large(
        onPressed: (c == null || _dangXuLy) ? null : _chup,
        child: const Icon(Icons.camera),
      ),
    );
  }
}
