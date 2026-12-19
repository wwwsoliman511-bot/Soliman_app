import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? name;
  double sizeMb = 0;
  double target = 10;
  bool mute = false;

  Future<void> pick() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (result == null) return;
    final f = result.files.single;
    setState(() {
      name = f.name;
      sizeMb = f.size / 1024 / 1024;
      target = (sizeMb * 0.3).clamp(3, 100);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ضاغط سليمان')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              onPressed: pick,
              icon: const Icon(Icons.video_library),
              label: const Text('اختر فيديو'),
            ),
            const SizedBox(height: 20),
            if (name != null) ...[
              Text(name!, style: const TextStyle(fontSize: 16)),
              Text('الحجم: ${sizeMb.toStringAsFixed(1)} ميجا'),
              const SizedBox(height: 20),
              Text('أبغاه: ${target.round()} ميجا'),
              Slider(
                value: target,
                min: 3,
                max: sizeMb > 3 ? sizeMb : 4,
                divisions: 50,
                label: '${target.round()}',
                onChanged: (v) => setState(() => target = v),
              ),
              SwitchListTile(
                title: const Text('بدون صوت 🔇'),
                value: mute,
                onChanged: (v) => setState(() => mute = v),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('الضغط بنوصله بالسيرفر في الخطوة الجاية')),
                  );
                },
                child: const Text('اضغط الفيديو ✅'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
