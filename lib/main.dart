import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      builder: (c, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Home(),
    ));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final url = TextEditingController();
  List<MapEntry<String, String>> channels = [];
  String query = '', msg = 'الصق رابط M3U واضغط تحميل';

  Future<void> load() async {
    setState(() => msg = 'جاري التحميل...');
    try {
      final r = await http.get(Uri.parse(url.text.trim()));
      if (r.statusCode != 200) throw Exception();
      final found = <MapEntry<String, String>>[];
      String? name;
      for (var l in const LineSplitter().convert(utf8.decode(r.bodyBytes, allowMalformed: true))) {
        l = l.trim();
        if (l.startsWith('#EXTINF')) {
          name = l.substring(l.lastIndexOf(',') + 1);
        } else if (l.isNotEmpty && !l.startsWith('#') && name != null) {
          found.add(MapEntry(name, l));
          name = null;
        }
      }
      setState(() {
        channels = found;
        msg = 'عدد القنوات: ${found.length}';
      });
    } catch (_) {
      setState(() => msg = 'ما انفتح الرابط، تأكد منه');
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = channels
        .where((c) => c.key.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('IPTV')),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              TextField(controller: url, decoration: const InputDecoration(labelText: 'رابط M3U')),
              ElevatedButton(onPressed: load, child: const Text('تحميل')),
              Text(msg),
              TextField(
                  onChanged: (v) => setState(() => query = v),
                  decoration: const InputDecoration(labelText: 'بحث')),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (c, i) => ListTile(
                title: Text(list[i].key),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => Player(list[i].value))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class Player extends StatefulWidget {
  final String link;
  const Player(this.link, {super.key});
  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> {
  late final VideoPlayerController video;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    video = VideoPlayerController.networkUrl(Uri.parse(widget.link));
    video.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      video.play();
    }).catchError((_) {
      if (mounted) setState(() => failed = true);
    });
  }

  @override
  void dispose() {
    video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: failed
              ? const Text('القناة ما اشتغلت')
              : video.value.isInitialized
                  ? AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video))
                  : const CircularProgressIndicator(),
        ),
      );
}
