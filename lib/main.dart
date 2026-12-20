import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

final settings = Settings();

class Settings extends ChangeNotifier {
  bool darkMode = true;
  bool autoCompress = false;
  bool deleteOriginal = false;
  bool javascript = true;
  bool desktop = false;
  String quality = 'balanced';
  String homepage = 'https://www.google.com';
  String searchEngine = 'google';
  String downloadPath = '';

  String searchUrl(String q) {
    final e = Uri.encodeQueryComponent(q);
    switch (searchEngine) {
      case 'bing':
        return 'https://www.bing.com/search?q=$e';
      case 'duckduckgo':
        return 'https://duckduckgo.com/?q=$e';
      default:
        return 'https://www.google.com/search?q=$e';
    }
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    darkMode = p.getBool('darkMode') ?? darkMode;
    autoCompress = p.getBool('autoCompress') ?? autoCompress;
    deleteOriginal = p.getBool('deleteOriginal') ?? deleteOriginal;
    javascript = p.getBool('javascript') ?? javascript;
    desktop = p.getBool('desktop') ?? desktop;
    quality = p.getString('quality') ?? quality;
    homepage = p.getString('homepage') ?? homepage;
    searchEngine = p.getString('searchEngine') ?? searchEngine;
    downloadPath = p.getString('downloadPath') ?? downloadPath;
  }

  Future<void> save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('darkMode', darkMode);
    await p.setBool('autoCompress', autoCompress);
    await p.setBool('deleteOriginal', deleteOriginal);
    await p.setBool('javascript', javascript);
    await p.setBool('desktop', desktop);
    await p.setString('quality', quality);
    await p.setString('homepage', homepage);
    await p.setString('searchEngine', searchEngine);
    await p.setString('downloadPath', downloadPath);
  }
}

String extOf(String path) =>
    path.contains('.') ? path.split('.').last.toLowerCase() : '';

String fmtSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

Future<Directory> storageDir() async {
  final dir = settings.downloadPath.isEmpty
      ? await getApplicationDocumentsDirectory()
      : Directory(settings.downloadPath);
  await dir.create(recursive: true);
  return dir;
}

Future<String?> compressFile(String path, String quality) async {
  try {
    final dir = await storageDir();
    final name = path.split('/').last;
    final base = name.contains('.')
        ? name.substring(0, name.lastIndexOf('.'))
        : name;
    final e = extOf(path);
    if (['jpg', 'jpeg', 'png', 'webp'].contains(e)) {
      final q = quality == 'small' ? 40 : quality == 'high' ? 85 : 65;
      final out = '${dir.path}/${base}_compressed.jpg';
      final result = await FlutterImageCompress.compressAndGetFile(
        path,
        out,
        quality: q,
      );
      return result?.path;
    }
    final out = '${dir.path}/$base.zip';
    final encoder = ZipFileEncoder();
    encoder.create(out);
    await encoder.addFile(File(path));
    await encoder.close();
    return out;
  } catch (_) {
    return null;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await settings.load();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Soliman',
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFEFF6FF),
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF2563EB),
            brightness: Brightness.light,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF1E40AF),
            foregroundColor: Colors.white,
          ),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF020617),
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF2563EB),
            brightness: Brightness.dark,
          ).copyWith(
            primary: const Color(0xFF60A5FA),
            secondary: const Color(0xFF1E40AF),
            surface: const Color(0xFF0B1226),
            onSurface: Colors.white,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF050B1A),
            foregroundColor: Colors.white,
          ),
          cardTheme: const CardThemeData(color: Color(0xFF0B1226)),
          navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Color(0xFF050B1A),
            indicatorColor: Color(0xFF1E40AF),
          ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: Color(0xFF2563EB),
            foregroundColor: Colors.white,
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
          ),
          iconTheme: const IconThemeData(color: Color(0xFF60A5FA)),
          progressIndicatorTheme: const ProgressIndicatorThemeData(
            color: Color(0xFF60A5FA),
          ),
        ),
        themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light,
        home: const HomePage(),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: const [FilesTab(), BrowserTab(), SettingsTab()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.folder), label: 'ملفاتي'),
          NavigationDestination(icon: Icon(Icons.language), label: 'المتصفح'),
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
  List<File> files = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    refresh();
    settings.addListener(refresh);
  }

  @override
  void dispose() {
    settings.removeListener(refresh);
    super.dispose();
  }

  Future<void> refresh() async {
    final dir = await storageDir();
    final list = dir
        .listSync()
        .whereType<File>()
        .toList()
      ..sort((a, b) =>
          b.statSync().modified.compareTo(a.statSync().modified));
    if (mounted) {
      setState(() {
        files = list;
        loading = false;
      });
    }
  }

  IconData iconFor(String path) {
    final e = extOf(path);
    if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(e)) return Icons.image;
    if (['mp4', 'mov', 'mkv', 'webm'].contains(e)) return Icons.movie;
    if (['mp3', 'wav', 'm4a', 'ogg'].contains(e)) return Icons.music_note;
    if (e == 'pdf') return Icons.picture_as_pdf;
    if (['zip', 'rar', '7z'].contains(e)) return Icons.folder_zip;
    if (['txt', 'md', 'log'].contains(e)) return Icons.description;
    return Icons.insert_drive_file;
  }

  Future<void> pickAndCompress() async {
    final result = await FilePicker.platform.pickFiles();
    final path = result?.files.single.path;
    if (path == null || !mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        title: Text('جاري الضغط...'),
        content: LinearProgressIndicator(),
      ),
    );
    final out = await compressFile(path, settings.quality);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(out == null ? 'فشل الضغط' : 'تم الضغط ✅ $out')),
    );
    refresh();
  }

  Future<void> fileOptions(File file) async {
    final name = file.path.split('/').last;
    await showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(name), subtitle: Text(fmtSize(file.lengthSync()))),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: const Text('فتح'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ViewerPage(path: file.path)),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.compress),
            title: const Text('ضغط'),
            onTap: () async {
              Navigator.pop(context);
              final out = await compressFile(file.path, settings.quality);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(out == null ? 'فشل الضغط' : 'تم الضغط ✅')));
              }
              refresh();
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete, color: Colors.red),
            title: const Text('حذف'),
            onTap: () async {
              Navigator.pop(context);
              await file.delete();
              refresh();
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ملفاتي'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: refresh),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: pickAndCompress,
        icon: const Icon(Icons.compress),
        label: const Text('اختر واضغط'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : files.isEmpty
              ? const Center(child: Text('لا توجد ملفات بعد'))
              : ListView.builder(
                  itemCount: files.length,
                  itemBuilder: (_, i) {
                    final f = files[i];
                    return ListTile(
                      leading: Icon(iconFor(f.path), size: 36),
                      title: Text(f.path.split('/').last,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(fmtSize(f.lengthSync())),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ViewerPage(path: f.path)),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => fileOptions(f),
                      ),
                    );
                  },
                ),
    );
  }
}

class ViewerPage extends StatelessWidget {
  final String path;
  const ViewerPage({super.key, required this.path});
  @override
  Widget build(BuildContext context) {
    final name = path.split('/').last;
    final e = extOf(path);
    Widget body;
    if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(e)) {
      body = InteractiveViewer(child: Center(child: Image.file(File(path))));
    } else if (['mp4', 'mov', 'mkv', 'webm'].contains(e)) {
      body = VideoView(path: path);
    } else if (['mp3', 'wav', 'm4a', 'ogg'].contains(e)) {
      body = AudioView(path: path);
    } else if (e == 'pdf') {
      body = PdfViewPinch(
        controller: PdfControllerPinch(document: PdfDocument.openFile(path)),
      );
    } else if (['txt', 'md', 'log', 'json', 'xml', 'csv'].contains(e)) {
      body = FutureBuilder<String>(
        future: File(path).readAsString(),
        builder: (_, s) => s.hasData
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SelectableText(s.data!))
            : const Center(child: CircularProgressIndicator()),
      );
    } else {
      body = Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.insert_drive_file, size: 80),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(name, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => OpenFilex.open(path),
            icon: const Icon(Icons.open_in_new),
            label: const Text('فتح بتطبيق آخر'),
          ),
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(name), actions: [
        IconButton(
            icon: const Icon(Icons.open_in_new),
            onPressed: () => OpenFilex.open(path)),
      ]),
      body: body,
    );
  }
}

class VideoView extends StatefulWidget {
  final String path;
  const VideoView({super.key, required this.path});
  @override
  State<VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<VideoView> {
  late final VideoPlayerController c;
  @override
  void initState() {
    super.initState();
    c = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        if (mounted) setState(() {});
        c.play();
      });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
      VideoProgressIndicator(c, allowScrubbing: true),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
            icon: const Icon(Icons.replay_10),
            onPressed: () =>
                c.seekTo(c.value.position - const Duration(seconds: 10))),
        IconButton(
          icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow),
          onPressed: () =>
              setState(() => c.value.isPlaying ? c.pause() : c.play()),
        ),
        IconButton(
            icon: const Icon(Icons.forward_10),
            onPressed: () =>
                c.seekTo(c.value.position + const Duration(seconds: 10))),
      ]),
    ]);
  }
}

class AudioView extends StatefulWidget {
  final String path;
  const AudioView({super.key, required this.path});
  @override
  State<AudioView> createState() => _AudioViewState();
}

class _AudioViewState extends State<AudioView> {
  final player = AudioPlayer();
  bool playing = true;
  @override
  void initState() {
    super.initState();
    player.play(DeviceFileSource(widget.path));
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.music_note, size: 100),
        const SizedBox(height: 24),
        IconButton(
          iconSize: 72,
          icon: Icon(playing ? Icons.pause_circle : Icons.play_circle),
          onPressed: () async {
            if (playing) {
              await player.pause();
            } else {
              await player.resume();
            }
            setState(() => playing = !playing);
          },
        ),
      ]),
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
  bool lastJs = settings.javascript;
  bool lastDesktop = settings.desktop;
  static const downloadExts = [
    'zip', 'rar', '7z', 'pdf', 'mp4', 'mp3', 'jpg', 'jpeg', 'png',
    'webp', 'apk', 'doc', 'docx', 'xls', 'xlsx', 'mov', 'mkv', 'webm'
  ];

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(settings.javascript
          ? JavaScriptMode.unrestricted
          : JavaScriptMode.disabled)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => progress = p / 100);
        },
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
    if (settings.desktop) {
      controller.setUserAgent(
          'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36');
    }
    controller.loadRequest(Uri.parse(settings.homepage));
    settings.addListener(applySettings);
  }

  void applySettings() {
    if (settings.javascript != lastJs) {
      lastJs = settings.javascript;
      controller.setJavaScriptMode(settings.javascript
          ? JavaScriptMode.unrestricted
          : JavaScriptMode.disabled);
      controller.reload();
    }
    if (settings.desktop != lastDesktop) {
      lastDesktop = settings.desktop;
      controller.setUserAgent(settings.desktop
          ? 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36'
          : null);
      controller.reload();
    }
  }

  @override
  void dispose() {
    settings.removeListener(applySettings);
    super.dispose();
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
    if (settings.autoCompress) {
      await download(url, compress: true, quality: settings.quality);
      return;
    }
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
              onPressed: () => Navigator.pop(context, 'compress'
