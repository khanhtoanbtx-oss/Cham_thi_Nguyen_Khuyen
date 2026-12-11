import 'package:material_ui/material_ui.dart';

import 'du_lieu/kho.dart';
import 'giao_dien/man_hinh_chinh.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Kho.i.khoiTao();
  runApp(const UngDung());
}

class UngDung extends StatelessWidget {
  const UngDung({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chấm thi Nguyễn Khuyến',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F3A6E)),
        useMaterial3: true,
      ),
      home: const ManHinhChinh(),
    );
  }
}
