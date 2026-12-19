import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:archive/archive.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:light_compressor_v2/light_compressor_v2.dart';

void main() => runApp(const SoManApp());

class SoManApp extends StatelessWidget {
  const SoManApp({super.key});
  @override
  Widget build(BuildContext context) => const MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'So.Man',
        home: HomePage(),
      );
}

const themes = <List<Color>>[
  [Color(0xFF7B1FA2), Color(0xFF1976D2), Color(0xFF00ACC1)],
  [Color(0xFF00897B), Color(0xFF43A047), Color(0xFFC0CA33)],
  [Color(0xFFFF7043), Color(0xFFEC407A), Color(0xFFAB47BC)],
  [Color(0xFF263238), Color(0xFF37474F), Color(0xFF00838F)],
  [Color(0xFF283593), Color(0xFF6A1B9A), Color(0xFFAD1457)],
  [Color(0xFFEF6C00), Color(0xFFF9A825), Color(0xFF9E9D24)],
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String lang = 'ar';
  int theme = 0;
  int quality = 1;
  int category = 0;
  String? outputDir;
  PlatformFile? picked;
  String? resultPath;
  String? message;
  bool busy = false;
  bool showSettings = false;
  List<String> history = [];

  String t(String ar, String en) => lang == 'ar' ? ar : en;
  List<Color> get colors => themes[theme];

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  Future<void> loadSettings() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      lang = p.getString('lang') ?? 'ar';
      theme = p.getInt('theme') ?? 0;
      quality = p.getInt('quality') ?? 1;
      outputDir = p.getString('outputDir');
      history = p.getStringList('history') ?? [];
    });
  }

  Future<void> saveSettings() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('lang', lang);
    await p.setInt('theme', theme);
    await p.setInt('quality', quality);
    if (outputDir != null) await p.setString('outputDir', outputDir!);
    await p.setStringList('history', history);
  }

  String sizeText(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
  }

  Future<void> pick() async {
    PlatformFile? f;
    if (category == 0) {
      f = await FilePicker.pickFile(type: FileType.video);
    } else if (category == 1) {
      f = await FilePicker.pickFile(type: FileType.image);
    } else if (category == 2) {
      f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt'],
      );
    } else {
      f = await FilePicker.pickFile(type: FileType.any);
    }
    if (f != null) {
      setState(() {
        picked = f;
        resultPath = null;
        message = null;
      });
    }
  }

  Future<Directory> outDirectory() async {
    Directory dir;
    if (outputDir != null && outputDir!.isNotEmpty) {
      dir = Directory(outputDir!);
    } else {
      final base = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      dir = Directory('${base.path}/So.Man');
    }
    try {
      if (!await dir.exists()) await dir.create(recursive: true);
      final test = File('${dir.path}/.test');
      await test.writeAsString('ok');
      await test.delete();
      return dir;
    } catch (_) {
      final base = await getApplicationDocumentsDirectory();
      dir = Directory('${base.path}/So.Man');
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir;
    }
  }

  String baseName(String name) {
    final dot = name.lastIndexOf('.');
    final raw = dot > 0 ? name.substring(0, dot) : name;
    return raw.replaceAll(RegExp(r'[^\w\- ]'), '_');
  }

  Future<void> compress() async {
    final f = picked;
    if (f == null || f.path == null) return;
    setState(() {
      busy = true;
      message = null;
      resultPath = null;
    });
    try {
      final dir = await outDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final name = '${baseName(f.name)}_SoMan_$stamp';
      String outPath;

      if (category == 0) {
        final q = [VideoQuality.low, VideoQuality.medium, VideoQuality.high][quality];
        final result = await LightCompressor().compressVideo(
          path: f.path!,
          videoQuality: q,
          isMinBitrateCheckEnabled: false,
          video: Video(videoName: '$name.mp4'),
          android: AndroidConfig(isSharedStorage: true, saveAt: SaveAt.Movies),
          ios: IOSConfig(saveInGallery: false),
        );
        if (result is OnSuccess) {
          outPath = result.destinationPath;
          try {
            final src = File(outPath);
            final target = '${dir.path}/$name.mp4';
            if (await src.exists() && src.path != target) {
              await src.copy(target);
              outPath = target;
            }
          } catch (_) {}
        } else {
          throw Exception(t('فشل ضغط الفيديو', 'Video compression failed'));
        }
      } else if (category == 1) {
        outPath = '${dir.path}/$name.jpg';
        final q = [45, 70, 90][quality];
        final result = await FlutterImageCompress.compressAndGetFile(
          f.path!,
          outPath,
          quality: q,
          minWidth: 1920,
          minHeight: 1920,
        );
        if (result == null) {
          throw Exception(t('فشل ضغط الصورة', 'Image compression failed'));
        }
        outPath = result.path;
      } else {
        outPath = '${dir.path}/$name.zip';
        final bytes = await File(f.path!).readAsBytes();
        final archive = Archive()..add(ArchiveFile.bytes(f.name, bytes));
        final zipBytes = ZipEncoder().encodeBytes(archive);
        await File(outPath).writeAsBytes(zipBytes);
      }

      final outFile = File(outPath);
      final outSize = await outFile.exists() ? await outFile.length() : 0;
      setState(() {
        resultPath = outPath;
        message =
            '${t('تم الضغط بنجاح', 'Compressed successfully')}\n${t('الحجم الجديد', 'New size')}: ${sizeText(outSize)}\n$outPath';
        history = [outPath, ...history].take(30).toList();
      });
      await saveSettings();
    } catch (e) {
      setState(() => message = '${t('حدث خطأ', 'Error')}: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chooseFolder() async {
    final path = await FilePicker.getDirectoryPath();
    if (path != null) {
      setState(() => outputDir = path);
      await saveSettings();
    }
  }

  Widget gradientButton(String text, IconData icon, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 8),
            Text(text,
                style: const TextStyle(
                    color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget settingsBody() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(t('الإعدادات', 'Settings'),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        Text(t('اللغة', 'Language'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(children: [
          ChoiceChip(
            label: const Text('العربية'),
            selected: lang == 'ar',
            onSelected: (_) async {
              setState(() => lang = 'ar');
              await saveSettings();
            },
          ),
          const SizedBox(width: 10),
          ChoiceChip(
            label: const Text('English'),
            selected: lang == 'en',
            onSelected: (_) async {
              setState(() => lang = 'en');
              await saveSettings();
            },
          ),
        ]),
        const SizedBox(height: 24),
        Text(t('الثيمات', 'Themes'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: List.generate(themes.length, (i) {
            return InkWell(
              onTap: () async {
                setState(() => theme = i);
                await saveSettings();
              },
              child: Container(
                width: 72,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: themes[i]),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: theme == i ? Colors.black : Colors.transparent, width: 3),
                ),
                child: theme == i
                    ? const Icon(Icons.check, color: Colors.white)
                    : null,
              ),
            );
          }),
        ),
        const SizedBox(height: 24),
        Text(t('جودة الضغط', 'Compression quality'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, children: [
          for (int i = 0; i < 3; i++)
            ChoiceChip(
              label: Text([
                t('حجم صغير', 'Small size'),
                t('متوازنة', 'Balanced'),
                t('جودة عالية', 'High quality')
              ][i]),
              selected: quality == i,
              onSelected: (_) async {
                setState(() => quality = i);
                await saveSettings();
              },
            ),
        ]),
        const SizedBox(height: 24),
        Text(t('مكان التخزين', 'Storage location'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(outputDir ?? t('الافتراضي داخل مجلد So.Man', 'Default So.Man folder')),
        const SizedBox(height: 10),
        gradientButton(t('تغيير مكان التخزين', 'Change storage location'),
            Icons.folder_open, chooseFolder),
        const SizedBox(height: 28),
        const Divider(),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('So.Man'),
          subtitle: Text('Version 2.0'),
        ),
      ],
    );
  }

  Widget homeBody() {
    final cats = [
      (Icons.videocam, t('فيديو', 'Video')),
      (Icons.image, t('صور', 'Images')),
      (Icons.description, t('مستندات', 'Documents')),
      (Icons.folder_zip, t('ملفات', 'Files')),
    ];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(children: [
            const Icon(Icons.compress, color: Colors.white, size: 56),
            const SizedBox(height: 10),
            const Text('So.Man',
                style: TextStyle(
                    color: Colors.white, fontSize: 34, fontWeight: FontWeight.bold)),
            Text(t('ضغط الفيديو والصور والمستندات والملفات',
                    'Compress videos, images, documents and files'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16)),
          ]),
        ),
        const SizedBox(height: 20),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 2.2,
          children: List.generate(cats.length, (i) {
            final selected = category == i;
            return InkWell(
              onTap: () => setState(() {
                category = i;
                picked = null;
                message = null;
              }),
              child: Container(
                decoration: BoxDecoration(
                  gradient: selected ? LinearGradient(colors: colors) : null,
                  color: selected ? null : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(cats[i].$1,
                        color: selected ? Colors.white : Colors.black87),
                    const SizedBox(width: 8),
                    Text(cats[i].$2,
                        style: TextStyle(
                            color: selected ? Colors.white : Colors.black87,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),
        gradientButton(t('اختر ملف', 'Choose file'), Icons.attach_file,
            busy ? null : pick),
        if (picked != null) ...[
          const SizedBox(height: 18),
          Card(
            child: ListTile(
              leading: const Icon(Icons.insert_drive_file),
              title: Text(picked!.name),
              subtitle: Text(
                  '${t('الحجم', 'Size')}: ${sizeText(picked!.lengthSync() ?? 0)}'),
            ),
          ),
          const SizedBox(height: 14),
          gradientButton(t('اضغط الآن', 'Compress now'), Icons.compress,
              busy ? null : compress),
        ],
        if (busy) ...[
          const SizedBox(height: 20),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 10),
          Center(child: Text(t('جاري الضغط...', 'Compressing...'))),
        ],
        if (message != null) ...[
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(message!, style: const TextStyle(fontSize: 16)),
            ),
          ),
        ],
        if (history.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(t('آخر الملفات المضغوطة', 'Recent compressed files'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...history.take(10).map((path) => Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle, color: Colors.green),
                  title: Text(path.split('/').last),
                  subtitle: Text(path),
                ),
              )),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('So.Man'),
          flexibleSpace: Container(
            decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
          ),
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: Icon(showSettings ? Icons.home : Icons.settings),
              onPressed: () => setState(() => showSettings = !showSettings),
            ),
          ],
        ),
        body: showSettings ? settingsBody() : homeBody(),
      ),
    );
  }
}
