import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:archive/archive.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:light_compressor_v2/light_compressor_v2.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:open_filex/open_filex.dart';
import 'package:video_player/video_player.dart';
import 'package:audioplayers/audioplayers.dart';import 'package:pdfx/pdfx.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Soliman',
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.amber, brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: const HomePage(),
    );
  }
}

class Settings {
  String quality = 'balanced';
  String searchEngine = 'google';
  String homepage = 'https://www.google.com';
  bool desktop = false, javascript = true, notifications = true;
  bool autoCompress = false, deleteOriginal = true, wifiOnly = false;
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    quality = p.getString('quality') ?? quality;
    searchEngine = p.getString('searchEngine') ?? searchEngine;
    homepage = p.getString('homepage') ?? homepage;
    desktop = p.getBool('desktop') ?? desktop;
    javascript = p.getBool('javascript') ?? javascript;
    notifications = p.getBool('notifications') ?? notifications;
    autoCompress = p.getBool('autoCompress') ?? autoCompress;
    deleteOriginal = p.getBool('deleteOriginal') ?? deleteOriginal;
    wifiOnly = p.getBool('wifiOnly') ?? wifiOnly;
  }
  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('quality', quality);
    await p.setString('searchEngine', searchEngine);
    await p.setString('homepage', homepage);
    await p.setBool('desktop', desktop);
    await p.setBool('javascript', javascript);
    await p.setBool('notifications', notifications);
    await p.setBool('autoCompress', autoCompress);
    await p.setBool('deleteOriginal', deleteOriginal);
    await p.setBool('wifiOnly', wifiOnly);
  }
  String searchUrl(String q) {
    final e = Uri.encodeQueryComponent(q);
    if (searchEngine == 'duck') return 'https://duckduckgo.com/?q=$e';
    if (searchEngine == 'bing') return 'https://www.bing.com/search?q=$e';
    return 'https://www.google.com/search?q=$e';
  }
}

final settings = Settings();
String extOf(String path) {
  final n = path.split('/').last;
  final i = n.lastIndexOf('.');
  return i < 0 ? '' : n.substring(i + 1).toLowerCase();
}
bool isImage(String e) => ['jpg','jpeg','png','webp','heic','bmp','gif'].contains(e);
bool isVideo(String e) => ['mp4','mov','mkv','avi','webm'].contains(e);
bool isAudio(String e) => ['mp3','wav','m4a','ogg','aac','flac'].contains(e);
String sizeText(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  if (b < 1024 * 1024 * 1024) {
    return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

Future<String?> compressFile(String path, String quality) async {
  final e = extOf(path);
  final dir = (await getApplicationDocumentsDirectory()).path;
  final base = path.split('/').last.split('.').first;
  final stamp = DateTime.now().millisecondsSinceEpoch;
  if (isImage(e)) {
    final q = quality == 'small' ? 40 : quality == 'high' ? 85 : 65;
    final w = quality == 'small' ? 800 : quality == 'high' ? 1920 : 1280;
    final out = '$dir/${base}_compressed_$stamp.jpg';
    final r = await FlutterImageCompress.compressAndGetFile(
        path, out, quality: q, minWidth: w, minHeight: w);
    return r?.path;
  }
  if (isVideo(e)) {
    final vq = quality == 'small'
        ? VideoQuality.very_low
        : quality == 'high' ? VideoQuality.medium : VideoQuality.low;
    final response = await LightCompressor().compressVideo(
      path: path, videoQuality: vq, isMinBitrateCheckEnabled: false,
      video: Video(videoName: '${base}_compressed_$stamp.mp4'),
      android: AndroidConfig(isSharedStorage: false, saveAt: SaveAt.Movies),
      ios: IOSConfig(saveInGallery: false),
    );
    if (response is OnSuccess) return response.destinationPath;
    return null;
  }
  final bytes = await File(path).readAsBytes();
  final archive = Archive()
    ..addFile(ArchiveFile(path.split('/').last, bytes.length, bytes));
  final zipped = ZipEncoder().encode(archive);
  if (zipped == null) return null;
  final out = '$dir/${base}_compressed_$stamp.zip';
  await File(out).writeAsBytes(zipped);
  return out;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  bool ready = false;
  String status = 'اختر ملف لضغطه';
  @override
  void initState() {
    super.initState();
    settings.load().then((_) => setState(() => ready = true));
  }
  Future<void> pickAndCompress() async {
    final picked = await FilePicker.pickFiles();
    final path = picked.isEmpty ? null : picked.first.path;
    if (path == null) return;
    setState(() => status = 'جاري الضغط...');
    try {
      final out = await compressFile(path, settings.quality);
      setState(() => status = out == null ? 'فشل الضغط' : 'تم ✅\n$out');
    } catch (err) {
      setState(() => status = 'خطأ: $err');
    }
  }
  void info(String t, String b) => showDialog(
        context: context,
        builder: (_) => AlertDialog(title: Text(t), content: Text(b), actions: [
          TextButton(onPressed: () => Navigator.pop(context),
              child: const Text('تمام'))
        ]),
      );
  void chooseQuality() => showDialog(
        context: context,
        builder: (_) => SimpleDialog(title: const Text('جودة الضغط'), children: [
          for (final q in ['small', 'balanced', 'high'])
            SimpleDialogOption(
              onPressed: () {
                setState(() => settings.quality = q);
                settings.save();
                Navigator.pop(context);
              },
              child: Text(q == 'small'
                  ? 'صغير - توفير أكثر' : q == 'high' ? 'عالي' : 'متوازن'),
            ),
        ]),
      );
  Widget tile(IconData i, Color c, String t, String s, VoidCallback f) =>
      ListTile(
        leading: CircleAvatar(
            backgroundColor: c.withOpacity(0.2), child: Icon(i, color: c)),
        title: Text(t), subtitle: Text(s),
        trailing: const Icon(Icons.chevron_left), onTap: f,
      );
  Widget switchTile(IconData i, Color c, String t, bool v,
          ValueChanged<bool> f) =>
      SwitchListTile(
        secondary: CircleAvatar(
            backgroundColor: c.withOpacity(0.2), child: Icon(i, color: c)),
        title: Text(t), value: v,
        onChanged: (x) { setState(() => f(x)); settings.save(); },
      );
  Widget homeTab() => ListView(padding: const EdgeInsets.all(16), children: [
        Card(color: Colors.amber, child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Soliman', style: TextStyle(fontSize: 26,
                fontWeight: FontWeight.bold, color: Colors.black)),
            const Text('ضغط وتنزيل وملفات بتوفير النت',
                style: TextStyle(color: Colors.black87)),
            const SizedBox(height: 12),
            Text(status, style: const TextStyle(color: Colors.black87)),
          ]),
        )),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: pickAndCompress,
            icon: const Icon(Icons.folder_open),
            label: const Text('اختر ملف واضغطه')),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () => setState(() => tab = 2),
            icon: const Icon(Icons.folder),
            label: const Text('افتح مدير الملفات')),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () => setState(() => tab = 1),
            icon: const Icon(Icons.language),
            label: const Text('افتح المتصفح ونزّل')),
      ]);
  Widget settingsTab() => ListView(children: [
        const Padding(padding: EdgeInsets.all(16),
            child: Text('الإعدادات',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
        tile(Icons.download, Colors.amber, 'إعدادات التنزيل',
            'الجودة: ${settings.quality}', chooseQuality),
        switchTile(Icons.notifications, Colors.orange, 'الإشعارات',
            settings.notifications, (v) => settings.notifications = v),
        tile(Icons.palette, Colors.purple, 'السمة', 'غامق - أصفر',
            () => info('السمة', 'الثيم الغامق مفعّل حالياً')),
        tile(Icons.lock, Colors.teal, 'إعدادات الخزنة', 'حماية الملفات',
            () => info('الخزنة', 'قريباً')),
        tile(Icons.chat, Colors.green, 'حالة الواتساب', 'حفظ الحالات',
            () => info('حالة الواتساب', 'قريباً')),
        tile(Icons.cleaning_services, Colors.green, 'منظف واتساب',
            'تنظيف ملفات واتساب', () => info('منظف واتساب', 'قريباً')),
        tile(Icons.delete_sweep, Colors.red, 'منظف الملفات غير المرغوب بها',
            'حذف الملفات المؤقتة', () => info('المنظف', 'قريباً')),
        tile(Icons.storage, Colors.blue, 'تنظيف التخزين',
            'إدارة مساحة الجهاز', () => info('التخزين', 'قريباً')),
        tile(Icons.restore, Colors.cyan, 'استعادة محتوى تم حذفه',
            'استرجاع الملفات', () => info('الاستعادة', 'قريباً')),
        const Divider(),
        switchTile(Icons.compress, Colors.amber, 'ضغط تلقائي بعد التنزيل',
            settings.autoCompress, (v) => settings.autoCompress = v),
        switchTile(Icons.delete_outline, Colors.red, 'حذف الأصل بعد الضغط',
            settings.deleteOriginal, (v) => settings.deleteOriginal = v),
        switchTile(Icons.wifi, Colors.blue, 'التنزيل عبر Wi-Fi فقط',
            settings.wifiOnly, (v) => settings.wifiOnly = v),
        switchTile(Icons.desktop_windows, Colors.indigo, 'وضع سطح المكتب',
            settings.desktop, (v) => settings.desktop = v),
        switchTile(Icons.code, Colors.deepOrange, 'تفعيل JavaScript',
            settings.javascript, (v) => settings.javascript = v),
        const Divider(),
        tile(Icons.search, Colors.lightBlue, 'محرك البحث', settings.searchEngine,
            () => showDialog(context: context, builder: (_) =>
                SimpleDialog(title: const Text('محرك البحث'), children: [
                  for (final e in ['google', 'duck', 'bing'])
                    SimpleDialogOption(
                      onPressed: () {
                        setState(() => settings.searchEngine = e);
                        settings.save();
                        Navigator.pop(context);
                      }, child: Text(e)),
                ]))),
        tile(Icons.home, Colors.amber, 'الصفحة الرئيسية', settings.homepage,
            () => info('الصفحة الرئيسية', settings.homepage)),
        tile(Icons.star, Colors.amber, 'تقييم التطبيق', 'قيّمنا',
            () => info('شكراً', 'شكراً لدعمك')),
        tile(Icons.share, Colors.green, 'مشاركة التطبيق', 'شاركه مع أصدقائك',
            () => info('مشاركة', 'قريباً')),
        tile(Icons.update, Colors.blue, 'التحقق من وجود تحديثات', 'الإصدار 1.0',
            () => info('التحديثات', 'أنت على أحدث إصدار')),
        tile(Icons.info, Colors.grey, 'عن التطبيق', 'Soliman 1.0',
            () => info('عن التطبيق', 'تطبيق ضغط وتنزيل وملفات')),
        tile(Icons.feedback, Colors.pink, 'ملاحظات واقتراحات', 'راسلنا',
            () => info('ملاحظات', 'قريباً')),
        tile(Icons.privacy_tip, Colors.teal, 'سياسة الخصوصية', '',
            () => info('الخصوصية', 'بياناتك تبقى على جهازك')),
        tile(Icons.delete_forever, Colors.red, 'حذف الحساب والبيانات', '',
            () => info('حذف البيانات', 'قريباً')),
        const SizedBox(height: 24),
      ]);
  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Soliman')),
      body: tab == 0 ? homeTab()
          : tab == 1 ? const BrowserTab()
          : tab == 2 ? const FilesTab() : settingsTab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.language), label: 'المتصفح'),
          NavigationDestination(icon: Icon(Icons.folder), label: 'الملفات'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }
}

class FilesTab extends StatefulWidget {
  const FilesTab({super.key});
  @override
  State<FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends State<FilesTab> {
  String current = '/storage/emulated/0';
  List<FileSystemEntity> items = [];
  String error = '';
  String search = '';
  @override
  void initState() { super.initState(); init(); }
  Future<void> init() async {
    await Permission.storage.request();
    await Permission.manageExternalStorage.request();
    await load(current);
  }
  Future<void> load(String path) async {
    try {
      final list = await Directory(path).list().toList();
      list.sort((a, b) {
        final ad = a is Directory, bd = b is Directory;
        if (ad != bd) return ad ? -1 : 1;
        return a.path.toLowerCase().compareTo(b.path.toLowerCase());
      });
      setState(() { current = path; items = list; error = ''; });
    } catch (e) {
      setState(() => error = 'ما قدرت أفتح المجلد.\nامنح التطبيق إذن الملفات من إعدادات الجهاز.\n$e');
    }
  }
  IconData iconFor(FileSystemEntity e) {
    if (e is Directory) return Icons.folder;
    final x = extOf(e.path);
    if (isImage(x)) return Icons.image;
    if (isVideo(x)) return Icons.movie;
    if (isAudio(x)) return Icons.music_note;
    if (x == 'pdf') return Icons.picture_as_pdf;
    if (['txt','md','log'].contains(x)) return Icons.description;
    if (['zip','rar','7z'].contains(x)) return Icons.archive;
    if (x == 'apk') return Icons.android;
    return Icons.insert_drive_file;
  }
  Future<void> options(FileSystemEntity e) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.open_in_new),
            title: const Text('فتح'),
            onTap: () => Navigator.pop(context, 'open')),
        if (e is File)
          ListTile(leading: const Icon(Icons.compress),
              title: const Text('ضغط'),
              onTap: () => Navigator.pop(context, 'compress')),
        ListTile(leading: const Icon(Icons.drive_file_rename_outline),
            title: const Text('إعادة تسمية'),
            onTap: () => Navigator.pop(context, 'rename')),
        ListTile(leading: const Icon(Icons.delete, color: Colors.red),
            title: const Text('حذف'),
            onTap: () => Navigator.pop(context, 'delete')),
      ]),
    );
    if (!mounted || choice == null) return;
    if (choice == 'open') openItem(e);
    if (choice == 'compress' && e is File) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('جاري الضغط...')));
      final out = await compressFile(e.path, settings.quality);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(out == null ? 'فشل الضغط' : 'تم ✅ $out')));
      }
    }
    if (choice == 'delete') {
      await e.delete(recursive: true);
      load(current);
    }
    if (choice == 'rename') {
      final c = TextEditingController(text: e.path.split('/').last);
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('إعادة تسمية'),
          content: TextField(controller: c),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false),
                child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true),
                child: const Text('حفظ')),
          ],
        ),
      );
      if (ok == true && c.text.trim().isNotEmpty) {
        await e.rename('$current/${c.text.trim()}');
        load(current);
      }
    }
  }
  void openItem(FileSystemEntity e) {
    if (e is Directory) { load(e.path); return; }
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => ViewerPage(path: e.path)));
  }
  @override
  Widget build(BuildContext context) {
    final shown = items.where((e) =>
        e.path.split('/').last.toLowerCase().contains(search)).toList();
    return Column(children: [
      Padding(padding: const EdgeInsets.all(8), child: Row(children: [
        IconButton(icon: const Icon(Icons.arrow_upward), onPressed: () {
          final parent = Directory(current).parent.path;
          load(parent);
        }),
        Expanded(child: Text(current,
            maxLines: 1, overflow: TextOverflow.ellipsis)),
        IconButton(icon: const Icon(Icons.refresh),
            onPressed: () => load(current)),
      ])),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
        child: TextField(
          decoration: const InputDecoration(hintText: 'ابحث في هذا المجلد',
              border: OutlineInputBorder(), isDense: true),
          onChanged: (v) => setState(() => search = v.toLowerCase()),
        )),
      if (error.isNotEmpty)
        Expanded(child: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(error, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: init, child: const Text('طلب الإذن')),
          ]),
        )))
      else
        Expanded(child: ListView.builder(
          itemCount: shown.length,
          itemBuilder: (_, i) {
            final e = shown[i];
            final name = e.path.split('/').last;
            String sub = e is Directory ? 'مجلد' : extOf(e.path);
            if (e is File) {
              try { sub = sizeText(e.lengthSync()); } catch (_) {}
            }
            return ListTile(
              leading: Icon(iconFor(e),
                  color: e is Directory ? Colors.amber : null, size: 32),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(sub),
              onTap: () => openItem(e),
              onLongPress: () => options(e),
            );
          },
        )),
    ]);
  }
}

class ViewerPage extends StatelessWidget {
  final String path;
  const ViewerPage({super.key, required this.path});
  @override
  Widget build(BuildContext context) {
    final e = extOf(path);
    final name = path.split('/').last;
    Widget body;
    if (isImage(e)) {
      body = InteractiveViewer(child: Center(child: Image.file(File(path))));
    } else if (isVideo(e)) {
      body = VideoView(path: path);
    } else if (isAudio(e)) {
      body = AudioView(path: path);
    } else if (e == 'pdf') {
      body = PdfViewPinch(controller: PdfControllerPinch(document: PdfDocument.openFile(path)));
    } else if (['txt','md','log','json','xml','csv'].contains(e)) {
      body = FutureBuilder<String>(
  
