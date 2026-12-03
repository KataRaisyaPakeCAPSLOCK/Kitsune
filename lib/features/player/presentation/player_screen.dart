import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/kitsune_services.dart';
import '../../explore/data/anizen_api.dart';
import '../../library/data/library_repository.dart';
import 'embed/embed_player.dart';

const _pink = Color(0xFFF178A7);
const _muted = Color(0xFFA89EB2);
const _surface = Color(0xFF221B2D);
const _bg = Color(0xFF0D0B13);

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, this.detail, this.episode, this.api});

  final AnimeDetail? detail;
  final AnimeEpisode? episode;
  final AnizenApi? api;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final bool _ownsApi = widget.api == null;
  late final AnizenApi _api = widget.api ?? AnizenApi();
  late int _episodeIndex = _initialEpisodeIndex();
  late String _type = _pickType(_episode);
  int _serverIndex = 0;
  String? _resolvedUrl;
  bool _resolving = false;
  String? _error;
  LibraryRepository? _library;
  bool _libraryAttached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_libraryAttached) return;
    _libraryAttached = true;
    final services = KitsuneScope.maybeOf(context);
    _library = services?.library;
    final audio = services?.preferences.audioLanguage;
    if (audio == 'English' && (_episode?.streams.containsKey('dub') ?? false)) {
      _selectType('dub');
    }
    _recordWatch();
  }

  Future<void> _recordWatch() async {
    final library = _library;
    final detail = _detail;
    final episode = _episode;
    if (library == null || detail == null || episode == null) return;
    try {
      await library.recordWatch(
        anime: detail.anime,
        episodeNumber: episode.episodeNumber,
        episodeTitle: episode.displayTitle,
      );
    } catch (_) {
      // Watch history is best-effort and must not block the player.
    }
  }

  AnimeDetail? get _detail => widget.detail;
  AnimeEpisode? get _episode {
    final detail = _detail;
    if (detail == null || detail.episodes.isEmpty) return widget.episode;
    final index = _episodeIndex.clamp(0, detail.episodes.length - 1);
    return detail.episodes[index];
  }

  int _initialEpisodeIndex() {
    final detail = widget.detail;
    final episode = widget.episode;
    if (detail == null || episode == null) return 0;
    final index = detail.episodes.indexWhere((item) => item.id == episode.id);
    if (index >= 0) return index;
    final byNumber = detail.episodes
        .indexWhere((item) => item.episodeNumber == episode.episodeNumber);
    return byNumber >= 0 ? byNumber : 0;
  }

  String _pickType(AnimeEpisode? episode) {
    if (episode == null || episode.streams.isEmpty) return 'sub';
    for (final candidate in const ['sub', 'hsub', 'dub']) {
      if (episode.streams.containsKey(candidate)) return candidate;
    }
    return episode.streams.keys.first;
  }

  List<String> get _availableTypes {
    final episode = _episode;
    if (episode == null) return const [];
    final seen = <String>{};
    final types = <String>[];
    for (final candidate in const ['sub', 'hsub', 'dub']) {
      if (episode.streams.containsKey(candidate)) {
        final label = AnimeEpisode.typeLabel(candidate);
        if (seen.add(label)) types.add(candidate);
      }
    }
    for (final key in episode.streams.keys) {
      if (seen.add(AnimeEpisode.typeLabel(key))) types.add(key);
    }
    return types;
  }

  List<StreamServer> get _servers =>
      _episode?.streams[_type] ?? const <StreamServer>[];

  StreamServer? get _currentServer {
    final servers = _servers;
    if (servers.isEmpty) return null;
    return servers[_serverIndex.clamp(0, servers.length - 1)];
  }

  String? get _embedUrl => _resolvedUrl ?? _currentServer?.embed;

  @override
  void initState() {
    super.initState();
    _applyStream();
    if (_resolvedUrl == null) _resolveFallback();
  }

  void _applyStream() {
    final episode = _episode;
    if (episode == null) return;
    _type = _pickType(episode);
    _serverIndex = 0;
    _resolvedUrl = _currentServer?.embed;
    _error = null;
  }

  Future<void> _resolveFallback() async {
    final detail = _detail;
    final episode = _episode;
    if (detail == null || episode == null) {
      setState(() => _error = 'Episode tidak tersedia.');
      return;
    }
    setState(() {
      _resolving = true;
      _error = null;
    });
    try {
      final server = await _api.stream(
        detail.anime.id,
        episode.episodeNumber,
        type: _type == 'hsub' ? 'sub' : _type,
      );
      if (!mounted) return;
      setState(() {
        _resolvedUrl = server?.embed;
        _resolving = false;
        if (_resolvedUrl == null) {
          _error = 'Tautan streaming tidak ditemukan untuk episode ini.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _resolving = false;
        _error = '$error';
      });
    }
  }

  @override
  void dispose() {
    if (_ownsApi) _api.close();
    super.dispose();
  }

  void _selectType(String type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      _serverIndex = 0;
      _resolvedUrl = _currentServer?.embed;
      _error = null;
    });
    if (_resolvedUrl == null) _resolveFallback();
  }

  Future<void> _chooseServer() async {
    final servers = _servers;
    if (servers.isEmpty) return;
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pilih server',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              ...servers.asMap().entries.map((entry) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.value.name,
                        style: const TextStyle(color: Colors.white)),
                    trailing: entry.key == _serverIndex
                        ? const Icon(Icons.check, color: _pink)
                        : null,
                    onTap: () => Navigator.pop(context, entry.key),
                  )),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _serverIndex = selected;
      _resolvedUrl = _currentServer?.embed;
      _error = null;
    });
    if (_resolvedUrl == null) _resolveFallback();
  }

  void _changeEpisode(int offset) {
    final detail = _detail;
    if (detail == null || detail.episodes.isEmpty) return;
    final next = _episodeIndex + offset;
    if (next < 0 || next >= detail.episodes.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(offset > 0
                ? 'Ini episode terakhir yang tersedia.'
                : 'Ini episode pertama.')),
      );
      return;
    }
    setState(() {
      _episodeIndex = next;
      _applyStream();
    });
    if (_resolvedUrl == null) _resolveFallback();
    _recordWatch();
  }

  void _selectEpisode(int index) {
    setState(() {
      _episodeIndex = index;
      _applyStream();
    });
    if (_resolvedUrl == null) _resolveFallback();
    _recordWatch();
  }

  Future<void> _openExternal() async {
    final url = _embedUrl;
    if (url == null) return;
    final launched = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak bisa membuka browser.')),
      );
    }
  }

  void _openFullscreen() {
    final url = _embedUrl;
    if (url == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FullscreenPlayer(url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final episode = _episode;
    if (detail == null || episode == null) {
      return Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          foregroundColor: Colors.white,
          title: const Text('Pemutar'),
        ),
        body: const Center(
          child: Text('Tidak ada episode yang dipilih.',
              style: TextStyle(color: _muted)),
        ),
      );
    }
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(children: [
          _header(detail, episode),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _player(),
                const SizedBox(height: 16),
                _episodeHeader(detail, episode),
                const SizedBox(height: 14),
                _controls(detail, episode),
                if (detail.episodes.length > 1) ...[
                  const SizedBox(height: 22),
                  const Text('Episode lain',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  _episodeStrip(detail),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(AnimeDetail detail, AnimeEpisode episode) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 8, 6),
        child: Row(children: [
          IconButton(
            tooltip: 'Kembali',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.anime.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
                Text(
                  'Eps ${episode.episodeNumber}  •  ${episode.displayTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Layar penuh',
            onPressed: _embedUrl == null ? null : _openFullscreen,
            icon: const Icon(Icons.fullscreen_rounded,
                color: Colors.white70, size: 22),
          ),
          IconButton(
            tooltip: 'Buka di browser',
            onPressed: _embedUrl == null ? null : _openExternal,
            icon: const Icon(Icons.open_in_new_rounded,
                color: Colors.white70, size: 20),
          ),
        ]),
      );

  Widget _player() => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: ColoredBox(
            color: Colors.black,
            child: _resolving
                ? const Center(
                    child: CircularProgressIndicator(color: _pink),
                  )
                : _error != null
                    ? _playerError()
                    : _embedUrl == null
                        ? const Center(
                            child: Text('Streaming tidak tersedia.',
                                style: TextStyle(color: _muted)),
                          )
                        : EmbedPlayer(
                            key: ValueKey(_embedUrl),
                            url: _embedUrl!,
                          ),
          ),
        ),
      );

  Widget _playerError() => Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: _muted, size: 30),
              const SizedBox(height: 8),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _muted, fontSize: 11)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                TextButton(
                  onPressed: _resolveFallback,
                  child:
                      const Text('Coba lagi', style: TextStyle(color: _pink)),
                ),
                TextButton(
                  onPressed: _embedUrl == null ? null : _openExternal,
                  child: const Text('Buka browser',
                      style: TextStyle(color: _pink)),
                ),
              ]),
            ],
          ),
        ),
      );

  Widget _episodeHeader(AnimeDetail detail, AnimeEpisode episode) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(episode.displayTitle,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(
            [
              detail.anime.title,
              'Episode ${episode.episodeNumber}',
              if (detail.totalEpisodes > 0) 'dari ${detail.totalEpisodes}',
            ].join('  •  '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      );

  Widget _controls(AnimeDetail detail, AnimeEpisode episode) => Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_availableTypes.isNotEmpty) _typeSelector(),
          if (_servers.isNotEmpty)
            _chipButton(
              icon: Icons.dns_outlined,
              label: _currentServer?.name ?? 'Server',
              onTap: _chooseServer,
            ),
          _chipButton(
            icon: Icons.skip_previous_rounded,
            label: 'Sebelumnya',
            onTap: () => _changeEpisode(-1),
          ),
          _chipButton(
            icon: Icons.skip_next_rounded,
            label: 'Berikutnya',
            onTap: () => _changeEpisode(1),
          ),
        ],
      );

  Widget _typeSelector() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final type in _availableTypes)
            GestureDetector(
              onTap: () => _selectType(type),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: type == _type
                      ? const LinearGradient(
                          colors: [Color(0xFFED699F), Color(0xFF8952B6)])
                      : null,
                ),
                child: Text(
                  AnimeEpisode.typeLabel(type),
                  style: TextStyle(
                    color: type == _type ? Colors.white : _muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ]),
      );

  Widget _chipButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) =>
      Material(
        color: _surface,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 15, color: Colors.white),
              const SizedBox(width: 6),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  Widget _episodeStrip(AnimeDetail detail) => SizedBox(
        height: 38,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: detail.episodes.length,
          separatorBuilder: (_, __) => const SizedBox(width: 7),
          itemBuilder: (context, index) {
            final episode = detail.episodes[index];
            final selected = index == _episodeIndex;
            return Material(
              color: selected ? _pink : _surface,
              borderRadius: BorderRadius.circular(9),
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => _selectEpisode(index),
                child: Container(
                  alignment: Alignment.center,
                  constraints: const BoxConstraints(minWidth: 38),
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: Text('${episode.episodeNumber}',
                      style: TextStyle(
                          color: selected ? Colors.white : _muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            );
          },
        ),
      );
}

/// Full-screen player that locks the device to landscape while open.
class _FullscreenPlayer extends StatefulWidget {
  const _FullscreenPlayer({required this.url});

  final String url;

  @override
  State<_FullscreenPlayer> createState() => _FullscreenPlayerState();
}

class _FullscreenPlayerState extends State<_FullscreenPlayer> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            EmbedPlayer(url: widget.url),
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Keluar layar penuh',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_fullscreen_rounded,
                          color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
