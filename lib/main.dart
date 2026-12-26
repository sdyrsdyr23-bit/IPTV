import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

const gold = Color(0xFF4FD1C5);

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF0E1A2B)),
      builder: (c, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Home(),
    ));

class Channel {
  final String name, group, url;
  Channel(this.name, this.group, this.url);
  String get kind => url.contains('/movie/')
      ? 'movie'
      : url.contains('/series/')
          ? 'series'
          : 'live';
}

List<Channel> all = [];
Set<String> favs = {};

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final url = TextEditingController();
  String msg = '';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      favs = (p.getStringList('favs') ?? []).toSet();
      url.text = p.getString('url') ?? '';
      if (url.text.isNotEmpty) load();
    });
  }

  Future<void> load() async {
    setState(() => msg = 'جاري التحميل...');
    try {
      final link = url.text.trim();
      final r = await http.get(Uri.parse(link));
      if (r.statusCode != 200) throw Exception();
      final found = <Channel>[];
      String? name;
      var group = '';
      for (var l in const LineSplitter().convert(utf8.decode(r.bodyBytes, allowMalformed: true))) {
        l = l.trim();
        if (l.startsWith('#EXTINF')) {
          name = l.substring(l.lastIndexOf(',') + 1);
          group = RegExp('group-title="([^"]*)"').firstMatch(l)?.group(1) ?? 'أخرى';
        } else if (l.isNotEmpty && !l.startsWith('#') && name != null) {
          found.add(Channel(name, group, l));
          name = null;
        }
      }
      (await SharedPreferences.getInstance()).setString('url', link);
      if (!mounted) return;
      setState(() {
        all = found;
        msg = 'تم تحميل ${found.length}';
      });
    } catch (_) {
      if (mounted) setState(() => msg = 'ما انفتح الرابط، تأكد منه');
    }
  }

  Widget tile(String title, IconData icon, bool Function(Channel) test) => Card(
        color: const Color(0xFF17304A),
        child: InkWell(
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => Channels(title, all.where(test).toList()))),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 48, color: gold),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 20)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('IPTV'), backgroundColor: Colors.transparent),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            TextField(controller: url, decoration: const InputDecoration(labelText: 'رابط M3U')),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: load, child: const Text('تحميل القائمة')),
            Center(child: Text(msg)),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                tile('مباشر', Icons.live_tv, (c) => c.kind == 'live'),
                tile('أفلام', Icons.movie, (c) => c.kind == 'movie'),
                tile('مسلسلات', Icons.video_library, (c) => c.kind == 'series'),
                tile('المفضلة', Icons.star, (c) => favs.contains(c.url)),
              ],
            ),
          ]),
        ),
      );
}

class Channels extends StatefulWidget {
  final String title;
  final List<Channel> items;
  const Channels(this.title, this.items, {super.key});
  @override
  State<Channels> createState() => _ChannelsState();
}

class _ChannelsState extends State<Channels> {
  String query = '';
  String? group;

  Future<void> toggle(String u) async {
    setState(() => favs.contains(u) ? favs.remove(u) : favs.add(u));
    (await SharedPreferences.getInstance()).setStringList('favs', favs.toList());
  }

  @override
  Widget build(BuildContext context) {
    final groups = widget.items.map((c) => c.group).toSet().toList();
    final list = widget.items
        .where((c) =>
            (group == null || c.group == group) &&
            c.name.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(labelText: 'بحث')),
          ),
          SizedBox(
            height: 56,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final g in <String?>[null, ...groups])
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: ChoiceChip(
                      label: Text(g ?? 'الكل'),
                      selected: group == g,
                      onSelected: (_) => setState(() => group = g)),
                ),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (c, i) => ListTile(
                title: Text(list[i].name),
                trailing: IconButton(
                    icon: Icon(favs.contains(list[i].url) ? Icons.star : Icons.star_border, color: gold),
                    onPressed: () => toggle(list[i].url)),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => Player(list[i].url))),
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
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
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
    SystemChrome.setPreferredOrientations([]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Center(
            child: failed
                ? const Text('القناة ما اشتغلت')
                : video.value.isInitialized
                    ? AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video))
                    : const CircularProgressIndicator(),
          ),
          const SafeArea(child: BackButton()),
        ]),
      );
}
