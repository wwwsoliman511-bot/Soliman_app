import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:archive/archive.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:light_compressor_v2/light_compressor_v2.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Soliman',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class Settings {
  String quality = 'balanced';
  String searchEngine = 'google';
  String homepage = 'https://www.google.com';
  bool desktop = false;
  bool javascript = true;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    quality = p.getString('quality') ?? quality;
    searchEngine = p.getString('searchEngine') ?? searchEngine;
    homepage = p.getString('homepage') ?? homepage;
    desktop = p.getBool('desktop') ?? desktop;
    javascript = p.getBool('javascript') ?? javascript;
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('quality', quality);
    await p.setString('searchEngine', searchEngine);
    await p.setString('homepage', homepage);
    await p.setBool('desktop', desktop);
    await p.setBool('javascript', javascript);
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
  final name = path.split('/').last;
  final i = name.lastIndexOf('.');
  return i < 0 ? '' : name.substring(i + 1).toLowerCase();
}

bool isImage(String e) =>
    ['jpg', 'jpeg', 'png', 'webp', 'heic', 'bmp'].contains(e);
bool isVideo(String e) => ['mp4', 'mov', 'mkv', 'avi', 'webm'].contains(e);

Future<String?> compressFile(String path, String quality) async {
  final e = extOf(path);
  final dir = (await getApplicationDocumentsDirectory()).path;
  final base = path.split('/').last.split('.').first;
  final stamp = DateTime.now().millisecondsSinceEpoch;

  if (isImage(e)) {
    final q = quality == 'small' ? 40 : quality == 'high' ? 85 : 65;
    final w = quality == 'small' ? 800 : quality == 'high' ? 1920 : 1280;
    final out = '$dir/${base}_compressed_$stamp.jpg';
    final result = await FlutterImageCompress.compressAndGetFile(
      path,
      out,
      quality: q,
      minWidth: w,
      minHeight: w,
    );
    return result?.path;
  }

  if (isVideo(e)) {
    final vq = quality == 'small'
        ? VideoQuality.very_low
        : quality == 'high'
            ? VideoQuality.medium
            : VideoQuality.low;
    final response = await LightCompressor().compressVideo(
      path: path,
      videoQuality: vq,
      isMinBitrateCheckEnabled: false,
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

  Widget homeTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.compress, size: 80),
            const SizedBox(height: 16),
            Text(status, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: pickAndCompress,
              icon: const Icon(Icons.folder_open),
              label: const Text('اختر ملف واضغطه'),
            ),
          ],
        ),
      ),
    );
  }

  Widget settingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('جودة الضغط', style: TextStyle(fontWeight: FontWeight.bold)),
        RadioListTile<String>(
          title: const Text('صغير - توفير أكثر'),
          value: 'small',
          groupValue: settings.quality,
          onChanged: (v) => setState(() {
            settings.quality = v!;
            settings.save();
          }),
        ),
        RadioListTile<String>(
          title: const Text('متوازن'),
          value: 'balanced',
          groupValue: settings.quality,
          onChanged: (v) => setState(() {
            settings.quality = v!;
            settings.save();
          }),
        ),
        RadioListTile<String>(
          title: const Text('عالي'),
          value: 'high',
          groupValue: settings.quality,
          onChanged: (v) => setState(() {
            settings.quality = v!;
            settings.save();
          }),
        ),
        const Divider(),
        const Text('محرك البحث', style: TextStyle(fontWeight: FontWeight.bold)),
        DropdownButton<String>(
          value: settings.searchEngine,
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 'google', child: Text('Google')),
            DropdownMenuItem(value: 'duck', child: Text('DuckDuckGo')),
            DropdownMenuItem(value: 'bing', child: Text('Bing')),
          ],
          onChanged: (v) => setState(() {
            settings.searchEngine = v!;
            settings.save();
          }),
        ),
        TextFormField(
          initialValue: settings.homepage,
          decoration: const InputDecoration(labelText: 'الصفحة الرئيسية'),
          onFieldSubmitted: (v) {
            settings.homepage = v.trim();
            settings.save();
          },
        ),
        SwitchListTile(
          title: const Text('وضع سطح المكتب'),
          value: settings.desktop,
          onChanged: (v) => setState(() {
            settings.desktop = v;
            settings.save();
          }),
        ),
        SwitchListTile(
          title: const Text('تفعيل JavaScript'),
          value: settings.javascript,
          onChanged: (v) => setState(() {
            settings.javascript = v;
            settings.save();
          }),
        ),
        const Text('ملاحظة: تغييرات المتصفح تظهر بعد إغلاق التطبيق وفتحه.'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Soliman')),
      body: tab == 0
          ? homeTab()
          : tab == 1
              ? const BrowserTab()
              : settingsTab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.language), label: 'المتصفح'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }
}

class BrowserTab extends StatefulWidget {
  const BrowserTab({super.key});
  @override
  State<BrowserTab> createState() => _BrowserTabState();
}

class _BrowserTabState extends State<BrowserTab> {
  late final WebViewController controller;
  final address = TextEditingController();
  double progress = 0;

  static const downloadExts = [
    'zip', 'rar', '7z', 'pdf', 'mp4', 'mp3', 'jpg', 'jpeg', 'png',
    'webp', 'apk', 'doc', 'docx', 'xls', 'xlsx', 'mov', 'mkv', 'webm'
  ];

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(
          settings.javascript ? JavaScriptMode.unrestricted : JavaScriptMode.disabled)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => setState(() => progress = p / 100),
        onPageStarted: (url) => address.text = url,
        onNavigationRequest: (request) {
          final e = extOf(Uri.parse(request.url).path);
          if (downloadExts.contains(e)) {
            askBeforeDownload(request.url);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ));
      if (settings.desktop) controller.setUserAgent('Mozilla/5.0');
        controller.loadRequest(Uri.parse(settings.homepage));
  }

  void go(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    final isUrl = t.contains('.') && !t.contains(' ');
    final url = isUrl
        ? (t.startsWith('http') ? t : 'https://$t')
        : settings.searchUrl(t);
    controller.loadRequest(Uri.parse(url));
  }

  Future<void> askBeforeDownload(String url) async {
    if (!mounted) return;
    final name = Uri.decodeComponent(Uri.parse(url).path.split('/').last);
    final choice = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('قبل التنفيذ'),
        content: Text('تبغى تنزّل هذا الملف؟\n$name'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(context, 'normal'),
              child: const Text('تنزيل عادي')),
          FilledButton(
              onPressed: () => Navigator.pop(context, 'compress'),
              child: const Text('تنزيل ثم ضغط')),
        ],
      ),
    );
    if (choice == null) return;
    String quality = settings.quality;
    if (choice == 'compress' && mounted) {
      final q = await showDialog<String>(
        context: context,
        builder: (_) => SimpleDialog(
          title: const Text('اختر جودة الضغط'),
          children: [
            SimpleDialogOption(
                onPressed: () => Navigator.pop(context, 'small'),
                child: const Text('صغير - توفير أكثر')),
            SimpleDialogOption(
                onPressed: () => Navigator.pop(context, 'balanced'),
                child: const Text('متوازن')),
            SimpleDialogOption(
                onPressed: () => Navigator.pop(context, 'high'),
                child: const Text('عالي')),
          ],
        ),
      );
      if (q == null) return;
      quality = q;
    }
    await download(url, compress: choice == 'compress', quality: quality);
  }

  Future<void> download(String url,
      {required bool compress, required String quality}) async {
    final progressValue = ValueNotifier<double?>(null);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('جاري التنزيل...'),
        content: ValueListenableBuilder<double?>(
          valueListenable: progressValue,
          builder: (_, v, __) => LinearProgressIndicator(value: v),
        ),
      ),
    );
    try {
      final client = HttpClient();
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close();
      final dir = await getApplicationDocumentsDirectory();
      var name = Uri.decodeComponent(Uri.parse(url).path.split('/').last);
      if (name.isEmpty) name = 'file_${DateTime.now().millisecondsSinceEpoch}';
      final file = File('${dir.path}/$name');
      final sink = file.openWrite();
      var received = 0;
      await for (final chunk in res) {
        received += chunk.length;
        sink.add(chunk);
        if (res.contentLength > 0) {
          progressValue.value = received / res.contentLength;
        }
      }
      await sink.close();
      client.close();
      String message = 'تم التنزيل ✅\n${file.path}';
      if (compress) {
        final out = await compressFile(file.path, quality);
        if (out != null) {
          await file.delete();
          message = 'تم التنزيل والضغط وحذف الأصل ✅\n$out';
        } else {
          message = 'تم التنزيل، بس فشل الضغط\n${file.path}';
        }
      }
      if (mounted) {
        Navigator.pop(context);
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            content: Text(message),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('تمام'))
            ],
          ),
        );
      }
    } catch (err) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('خطأ: $err')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () async {
                    if (await controller.canGoBack()) controller.goBack();
                  }),
              IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () async {
                    if (await controller.canGoForward()) controller.goForward();
                  }),
              IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: controller.reload),
              IconButton(
                  icon: const Icon(Icons.home),
                  onPressed: () =>
                      controller.loadRequest(Uri.parse(settings.homepage))),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: TextField(
            controller: address,
            decoration: const InputDecoration(
              hintText: 'ابحث أو اكتب رابط',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onSubmitted: go,
          ),
        ),
        if (progress < 1) LinearProgressIndicator(value: progress),
        Expanded(child: WebViewWidget(controller: controller)),
      ],
    );
  }
}
