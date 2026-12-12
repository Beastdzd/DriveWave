import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DriveWaveApp());
}

class DriveWaveApp extends StatelessWidget {
  const DriveWaveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'DriveWave',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0A0A),
        primaryColor: const Color(0xFFE53935),
      ),
      home: const PlayerHome(),
    );
  }
}

class PlayerHome extends StatefulWidget {
  const PlayerHome({super.key});

  @override
  State<PlayerHome> createState() => _PlayerHomeState();
}

class _PlayerHomeState extends State<PlayerHome> {
  final AudioPlayer _player = AudioPlayer();
  final YoutubeExplode _yt = YoutubeExplode();
  final TextEditingController _searchCtrl = TextEditingController();

  List _results = [];
  List _favorites = [];
  bool _loading = false;
  bool _showFavs = false;
  int _currentIndex = -1;
  String _currentTitle = 'DriveWave جاهز';
  String _currentAuthor = 'اختر مقطعاً أو ابحث بالاسم';
  String _currentThumb = '';

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _search('أغاني سيارات حماسية');
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _playNext();
      }
    });
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('favs') ?? [];
    setState(() {
      _favorites = raw.map((e) => jsonDecode(e)).toList();
    });
  }

  Future<void> _toggleFavorite(dynamic item) async {
    final prefs = await SharedPreferences.getInstance();
    final exists = _favorites.any((e) => e['id'] == item['id']);
    setState(() {
      if (exists) {
        _favorites.removeWhere((e) => e['id'] == item['id']);
      } else {
        _favorites.insert(0, item);
      }
    });
    await prefs.setStringList(
      'favs',
      _favorites.map((e) => jsonEncode(e)).toList(),
    );
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _showFavs = false;
    });
    try {
      final searchList = await _yt.search.search(query);
      final items = searchList.take(20).map((v) => {
            'id': v.id.value,
            'title': v.title,
            'author': v.author,
            'thumb': v.thumbnails.mediumResUrl,
          }).toList();
      setState(() => _results = items);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر جلب النتائج: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _playTrack(dynamic track, int index) async {
    setState(() {
      _loading = true;
      _currentIndex = index;
      _currentTitle = track['title'] ?? '';
      _currentAuthor = track['author'] ?? '';
      _currentThumb = track['thumb'] ?? '';
    });
    try {
      final manifest = await _yt.videos.streamsClient.getManifest(track['id']);
      final mp4Audios = manifest.audioOnly
          .where((s) => s.container.name.toLowerCase() == 'mp4')
          .toList();
      final audioInfo = mp4Audios.isNotEmpty
          ? mp4Audios.sortByBitrate().last
          : manifest.audioOnly.sortByBitrate().last;

      await _player.setAudioSource(
        AudioSource.uri(
          audioInfo.url,
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Linux; Android 8.1.0) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36',
          },
        ),
      );
      await _player.play();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل التشغيل: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _playNext() {
    final list = _showFavs ? _favorites : _results;
    if (list.isEmpty) return;
    final next = (_currentIndex + 1) % list.length;
    _playTrack(list[next], next);
  }

  void _playPrev() {
    final list = _showFavs ? _favorites : _results;
    if (list.isEmpty) return;
    final prev = (_currentIndex - 1 + list.length) % list.length;
    _playTrack(list[prev], prev);
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _player.dispose();
    _yt.close();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeList = _showFavs ? _favorites : _results;

    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: 310,
              decoration: const BoxDecoration(
                color: Color(0xFF141414),
                border: Border(right: BorderSide(color: Color(0xFF262626))),
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.graphic_eq, color: Color(0xFFE53935), size: 26),
                      const SizedBox(width: 8),
                      const Text(
                        'DriveWave',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      if (_loading)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFFE53935),
                          ),
                        ),
                    ],
                  ),
                  Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _currentThumb.isNotEmpty
                            ? Image.network(
                                _currentThumb,
                                height: 115,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _placeholderArt(),
                              )
                            : _placeholderArt(),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _currentTitle,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _currentAuthor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                  StreamBuilder<Duration>(
                    stream: _player.positionStream,
                    builder: (context, snapshot) {
                      final pos = snapshot.data ?? Duration.zero;
                      final total = _player.duration ?? Duration.zero;
                      final maxVal = total.inSeconds > 0 ? total.inSeconds.toDouble() : 1.0;
                      final curVal = pos.inSeconds.toDouble().clamp(0.0, maxVal);
                      return Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                              trackHeight: 4,
                            ),
                            child: Slider(
                              value: curVal,
                              max: maxVal,
                              activeColor: const Color(0xFFE53935),
                              inactiveColor: const Color(0xFF333333),
                              onChanged: (v) => _player.seek(Duration(seconds: v.toInt())),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_fmt(pos), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                Text(_fmt(total), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  StreamBuilder<PlayerState>(
                    stream: _player.playerStateStream,
                    builder: (context, snapshot) {
                      final playing = snapshot.data?.playing ?? false;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            iconSize: 38,
                            icon: const Icon(Icons.skip_previous_rounded),
                            onPressed: _playPrev,
                          ),
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: const Color(0xFFE53935),
                            child: IconButton(
                              iconSize: 40,
                              color: Colors.white,
                              icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                              onPressed: () => playing ? _player.pause() : _player.play(),
                            ),
                          ),
                          IconButton(
                            iconSize: 38,
                            icon: const Icon(Icons.skip_next_rounded),
                            onPressed: _playNext,
                          ),
                        ],
                      );
                    },
                  ),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _showFavs
                            ? const Color(0xFFE53935)
                            : const Color(0xFF242424),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: Icon(_showFavs ? Icons.explore : Icons.favorite),
                      label: Text(
                        _showFavs ? 'العودة للقائمة' : 'المفضلة (${_favorites.length})',
                        style: const TextStyle(fontSize: 15),
                      ),
                      onPressed: () => setState(() => _showFavs = !_showFavs),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            textInputAction: TextInputAction.search,
                            onSubmitted: _search,
                            style: const TextStyle(fontSize: 16),
                            decoration: InputDecoration(
                              hintText: 'ابحث عن أغنية، سورة، أو فنان...',
                              filled: true,
                              fillColor: const Color(0xFF1C1C1C),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE53935),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.search),
                            label: const Text('بحث', style: TextStyle(fontSize: 16)),
                            onPressed: () => _search(_searchCtrl.text),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 42,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        _chip('راي جزائري'),
                        _chip('قرآن كريم'),
                        _chip('موسيقى هادئة'),
                        _chip('أغاني حماسية'),
                        _chip('شعبي'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: activeList.isEmpty
                        ? Center(
                            child: Text(
                              _loading ? 'جاري تحميل المقاطع...' : 'لا توجد مقاطع حالياً، اضغط على أحد التصنيفات أعلاه',
                              style: const TextStyle(color: Colors.grey, fontSize: 16),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            itemCount: activeList.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, color: Color(0xFF1F1F1F)),
                            itemBuilder: (context, index) {
                              final item = activeList[index];
                              final isFav = _favorites.any((e) => e['id'] == item['id']);
                              final isPlaying = index == _currentIndex && !_showFavs;
                              return Container(
                                decoration: BoxDecoration(
                                  color: isPlaying ? const Color(0xFF261212) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ListTile(
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.network(
                                      item['thumb'] ?? '',
                                      width: 64,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        width: 64,
                                        height: 48,
                                        color: const Color(0xFF222222),
                                        child: const Icon(Icons.music_note, color: Colors.red),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    item['title'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: isPlaying ? FontWeight.bold : FontWeight.normal,
                                      color: isPlaying ? const Color(0xFFE53935) : Colors.white,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item['author'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                                  ),
                                  trailing: IconButton(
                                    icon: Icon(
                                      isFav ? Icons.favorite : Icons.favorite_border,
                                      color: isFav ? Colors.red : Colors.grey,
                                      size: 26,
                                    ),
                                    onPressed: () => _toggleFavorite(item),
                                  ),
                                  onTap: () => _playTrack(item, index),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        backgroundColor: const Color(0xFF1F1F1F),
        label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14)),
        onPressed: () {
          _searchCtrl.text = label;
          _search(label);
        },
      ),
    );
  }

  Widget _placeholderArt() {
    return Container(
      height: 115,
      width: double.infinity,
      color: const Color(0xFF222222),
      child: const Icon(Icons.directions_car_filled, size: 54, color: Color(0xFFE53935)),
    );
  }
}
