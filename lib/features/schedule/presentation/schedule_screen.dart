import 'package:flutter/material.dart';

import '../../../core/services/kitsune_preferences.dart';
import '../../../core/services/kitsune_services.dart';
import '../../../core/widgets/kitsune_image.dart';
import '../../detail/presentation/detail_screen.dart';
import '../../explore/data/anizen_api.dart';

const _background = Color(0xFF0D0B13);
const _surface = Color(0xFF1C1725);
const _muted = Color(0xFFA69BAF);
const _pink = Color(0xFFF178A7);

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, this.api});

  final AnizenApi? api;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late final bool _ownsApi = widget.api == null;
  late final AnizenApi _api = widget.api ?? AnizenApi();
  DateTime _selectedDate = _today();
  late Future<List<AnimeScheduleItem>> _schedule =
      _api.schedule(date: _dateParam(_selectedDate));
  final Set<String> _reminders = {};
  KitsunePreferences? _prefs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prefs = KitsuneScope.maybeOf(context)?.preferences;
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static String _dateParam(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static const _weekdays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  bool get _isToday => _selectedDate == _today();

  String get _dateLabel {
    if (_isToday) return 'Hari Ini';
    final weekday = _weekdays[_selectedDate.weekday - 1];
    final month = _months[_selectedDate.month - 1];
    return '$weekday, ${_selectedDate.day} $month ${_selectedDate.year}';
  }

  void _load() {
    setState(() {
      _schedule = _api.schedule(date: _dateParam(_selectedDate));
    });
  }

  void _shiftDate(int days) {
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: days));
      _schedule = _api.schedule(date: _dateParam(_selectedDate));
    });
  }

  Future<void> _openAnime(AnimeScheduleItem item) async {
    final directId = item.id?.trim();
    if (directId != null && directId.isNotEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DetailScreen(
            anime: AnimeItem(
              id: directId,
              title: item.title,
              poster: item.poster,
            ),
            api: _api,
          ),
        ),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(
      content: Text('Mencari ${item.title}...'),
      duration: const Duration(seconds: 2),
    ));
    try {
      final results = await _api.search(item.title);
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      if (results.isEmpty) {
        messenger.showSnackBar(SnackBar(
          content: Text('${item.title} belum tersedia di katalog.'),
        ));
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DetailScreen(anime: results.first, api: _api),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  void dispose() {
    if (_ownsApi) _api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              _load();
              try {
                await _schedule;
              } catch (_) {
                // The FutureBuilder already renders the error state.
              }
            },
            child: FutureBuilder<List<AnimeScheduleItem>>(
              future: _schedule,
              builder: (context, snapshot) => CustomScrollView(slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(children: [
                        const Expanded(
                          child: Text('Jadwal Tayang',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.5)),
                        ),
                        if (!_isToday)
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _selectedDate = _today();
                                _schedule = _api.schedule(
                                    date: _dateParam(_selectedDate));
                              });
                            },
                            style: TextButton.styleFrom(
                                foregroundColor: _pink,
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero),
                            child: const Text('Hari Ini',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                      ]),
                      const SizedBox(height: 16),
                      _dateSelector(),
                      const SizedBox(height: 20),
                      if (snapshot.connectionState == ConnectionState.waiting)
                        const Center(
                            child: Padding(
                                padding: EdgeInsets.all(24),
                                child: CircularProgressIndicator(color: _pink)))
                      else if (snapshot.hasError)
                        Center(
                            child: Column(children: [
                          Text('${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: _muted)),
                          TextButton(
                              onPressed: _load,
                              child: const Text('Coba lagi',
                                  style: TextStyle(color: _pink)))
                        ]))
                      else if (snapshot.data?.isEmpty ?? true)
                        const Center(
                            child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 30),
                          child: Text('Belum ada jadwal tayang.',
                              style: TextStyle(color: _muted)),
                        ))
                      else
                        ...snapshot.data!.asMap().entries.map(
                            (entry) => _scheduleCard(entry.key, entry.value)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _dateSelector() => Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          IconButton(
            tooltip: 'Hari sebelumnya',
            onPressed: () => _shiftDate(-1),
            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_dateLabel,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                if (!_isToday)
                  Text('${_selectedDate.year}',
                      style: const TextStyle(color: _muted, fontSize: 10)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Hari berikutnya',
            onPressed: () => _shiftDate(1),
            icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ),
        ]),
      );

  Widget _scheduleCard(int index, AnimeScheduleItem item) {
    final date = _dateParam(_selectedDate);
    final reminderKey = '$date-${item.title}';
    final prefs = _prefs;
    final hasReminder = prefs != null
        ? prefs.hasReminder(reminderKey)
        : _reminders.contains(reminderKey);
    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: () => _openAnime(item),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
            color: _surface, borderRadius: BorderRadius.circular(17)),
        child: Row(children: [
          SizedBox(
              width: 48,
              child: Text(item.time,
                  style: const TextStyle(
                      color: _pink,
                      fontSize: 12,
                      fontWeight: FontWeight.w800))),
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              width: 63,
              height: 68,
              child: item.poster == null
                  ? const DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                            Color(0xFFE66F9B),
                            Color(0xFF69439D),
                            Color(0xFF394B83),
                          ])),
                      child: Center(
                        child: Icon(Icons.movie_outlined,
                            size: 23, color: Colors.white70),
                      ),
                    )
                  : KitsuneImage(
                      url: item.poster,
                      fallback: const ColoredBox(
                        color: Color(0xFF2A2335),
                        child: Icon(Icons.movie_outlined,
                            size: 23, color: Colors.white70),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('Episode ${item.episode}',
                    style: const TextStyle(color: _muted, fontSize: 11)),
                const SizedBox(height: 4),
                const Text('Ketuk untuk melihat detail',
                    style: TextStyle(color: Color(0xFF7E7388), fontSize: 9)),
              ])),
          IconButton(
            tooltip: hasReminder ? 'Pengingat aktif' : 'Pasang pengingat',
            onPressed: () {
              if (prefs != null) {
                prefs.toggleReminder(ScheduleReminder(
                  key: reminderKey,
                  title: item.title,
                  time: item.time,
                  date: date,
                  episode: item.episode,
                  animeId: item.id,
                  poster: item.poster,
                ));
                setState(() {});
              } else {
                setState(() {
                  if (!_reminders.add(reminderKey)) {
                    _reminders.remove(reminderKey);
                  }
                });
              }
            },
            icon: Icon(
                hasReminder
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: hasReminder ? _pink : _muted,
                size: 21),
          ),
        ]),
      ),
    );
  }
}
