import 'package:flutter/material.dart';

import '../../../core/services/kitsune_services.dart';
import '../../auth/data/auth_service.dart';
import '../../library/data/library_repository.dart';
import 'profile_settings_screen.dart';

const _bg = Color(0xFF0D0B13);
const _panel = Color(0xFF1D1726);
const _muted = Color(0xFFA69BAF);
const _pink = Color(0xFFF178A7);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    this.onLogout,
    this.username = '',
    this.user,
    this.reloadToken = 0,
    this.onUserChanged,
    this.onOpenDownloads,
    super.key,
  });

  final VoidCallback? onLogout;
  final String username;
  final KitsuneUser? user;

  /// Incremented by the app shell whenever the Profil tab is opened so the
  /// per-user statistics are reloaded after favorites or history change.
  final int reloadToken;

  /// Called when the plan or display name changes so the shell can keep the
  /// signed-in user in sync.
  final ValueChanged<KitsuneUser>? onUserChanged;

  /// Switches the main shell to Koleksi -> Unduhan without losing session state.
  final VoidCallback? onOpenDownloads;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  LibraryRepository? _library;
  bool _attached = false;
  bool _loading = true;

  int _watchedAnime = 0;
  int _favorites = 0;
  int _watchedEpisodes = 0;

  bool _isPro = false;
  DateTime? _proUntil;
  bool _planBusy = false;

  @override
  void initState() {
    super.initState();
    _syncPlan();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadToken != widget.reloadToken) _loadStats();
    if (oldWidget.user != widget.user) _syncPlan();
  }

  void _syncPlan() {
    _isPro = widget.user?.isPro ?? false;
    _proUntil = widget.user?.proUntil;
  }

  String get _name {
    final fromUser = widget.user?.name;
    if (fromUser != null && fromUser.trim().isNotEmpty) return fromUser;
    return widget.username.isEmpty ? 'Pengguna Kitsune' : widget.username;
  }

  KitsuneAuth? get _auth => KitsuneScope.maybeOf(context)?.auth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_attached) return;
    _attached = true;
    _library = KitsuneScope.maybeOf(context)?.library;
    _loadStats();
  }

  Future<void> _loadStats() async {
    final library = _library;
    if (library == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        library.loadFavorites(),
        library.loadHistory(),
      ]);
      if (!mounted) return;
      final favorites = results[0] as List<FavoriteAnime>;
      final history = results[1] as List<WatchHistoryItem>;
      setState(() {
        _favorites = favorites.length;
        _watchedAnime = history.length;
        _watchedEpisodes = history.fold(
          0,
          (total, item) => total + item.episodeNumber,
        );
        _loading = false;
      });
    } catch (_) {
      // Keep the last known values; a failed refresh must not break the tab.
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: RefreshIndicator(
            color: _pink,
            backgroundColor: _panel,
            onRefresh: _loadStats,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                  sliver: SliverList(
                      delegate: SliverChildListDelegate([
                    _profileHeader(),
                    const SizedBox(height: 25),
                    _stats(),
                    const SizedBox(height: 21),
                    _premiumBanner(context),
                    const SizedBox(height: 21),
                    _settingsMenu(context),
                  ])),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _profileHeader() => Column(children: [
        Container(
          width: 82,
          height: 82,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF17AA8), Color(0xFF8B63C2)]),
          ),
          child: Text(
              _name.isEmpty ? '?' : _name.characters.first.toUpperCase(),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
        Text(_name,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Container(
          key: const ValueKey('plan-badge'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
              color: _isPro ? const Color(0xFF3C2846) : const Color(0xFF2A2433),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _isPro ? _pink.withValues(alpha: .55) : Colors.white12,
              )),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              _isPro
                  ? Icons.workspace_premium_rounded
                  : Icons.lock_open_rounded,
              size: 13,
              color: _isPro ? _pink : _muted,
            ),
            const SizedBox(width: 5),
            Text(_isPro ? 'Kitsune Pro' : 'Paket Free',
                style: TextStyle(
                    color: _isPro ? _pink : _muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ]),
        ),
      ]);

  Widget _stats() => Row(children: [
        _statCard(
          _loading ? '—' : '$_watchedAnime',
          'Ditonton',
          const ValueKey('profile-stat-watched'),
        ),
        const SizedBox(width: 10),
        _statCard(
          _loading ? '—' : '$_favorites',
          'Favorit',
          const ValueKey('profile-stat-favorites'),
        ),
        const SizedBox(width: 10),
        _statCard(
          _loading ? '—' : _watchTimeLabel,
          'Waktu',
          const ValueKey('profile-stat-time'),
        ),
      ]);

  /// Rough estimate: 24 minutes per episode number reached. History stores the
  /// latest episode per anime, so this grows with the user's progress.
  String get _watchTimeLabel {
    final hours = _watchedEpisodes * 24 / 60;
    if (hours == 0) return '0 j';
    if (hours < 10) {
      return '${hours.toStringAsFixed(1).replaceAll('.', ',')} j';
    }
    return '${hours.round()} j';
  }

  Widget _statCard(String value, String label, Key key) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
              color: _panel, borderRadius: BorderRadius.circular(15)),
          child: Column(children: [
            Text(value,
                key: key,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
          ]),
        ),
      );

  Widget _premiumBanner(BuildContext context) {
    if (_isPro) {
      return Container(
        key: const ValueKey('pro-active-card'),
        width: double.infinity,
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFB04E8A),
                Color(0xFF6F4AA6),
                Color(0xFF433A78)
              ]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.workspace_premium_rounded,
                color: Colors.white, size: 20),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Kitsune Pro aktif',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 7),
          Text(
            _proUntil == null
                ? 'Semua fitur Pro terbuka untuk akunmu.'
                : 'Aktif sampai ${_formatDate(_proUntil!)} • '
                    '${_daysLeft(_proUntil!)} hari lagi.',
            style: const TextStyle(
                color: Colors.white70, fontSize: 11, height: 1.45),
          ),
          const SizedBox(height: 13),
          SizedBox(
            height: 35,
            child: OutlinedButton(
              onPressed: _planBusy ? null : () => _openPremiumSettings(),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
                padding: const EdgeInsets.symmetric(horizontal: 15),
                shape: const StadiumBorder(),
              ),
              child: const Text('Kelola langganan',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      );
    }
    return Container(
      key: const ValueKey('premium-banner'),
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFD85496), Color(0xFF884DAF), Color(0xFF51417E)]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Upgrade ke Kitsune Pro',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('Tanpa iklan, kualitas 1080p, dan unduh offline.',
            style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
        const SizedBox(height: 13),
        SizedBox(
            height: 35,
            child: ElevatedButton(
              key: const ValueKey('trial-button'),
              onPressed: _planBusy ? null : _startTrial,
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF3E2D4B),
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 15)),
              child: _planBusy
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFF3E2D4B)),
                    )
                  : const Text('Coba Gratis 7 Hari',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            )),
      ]),
    );
  }

  Future<void> _startTrial() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Aktifkan Kitsune Pro?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'Uji coba gratis 7 hari. Semua fitur Pro langsung terbuka dan '
          'tidak ada biaya. Kamu bisa kembali ke paket Free kapan saja.',
          style: TextStyle(color: _muted, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            key: const ValueKey('confirm-trial-button'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Aktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _setPlan(true);
  }

  Future<void> _setPlan(bool pro) async {
    final auth = _auth;
    if (auth == null) {
      _showMessage('Sesi akun tidak tersedia. Masuk ulang lalu coba lagi.');
      return;
    }
    setState(() => _planBusy = true);
    try {
      final updated = await auth.setPlan(
        pro: pro,
        until: pro ? DateTime.now().add(const Duration(days: 7)) : null,
      );
      if (!mounted) return;
      setState(() {
        _isPro = updated.isPro;
        _proUntil = updated.proUntil;
        _planBusy = false;
      });
      widget.onUserChanged?.call(updated);
      _showMessage(
        pro
            ? 'Selamat! Kitsune Pro aktif selama 7 hari.'
            : 'Paketmu kembali ke Free.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _planBusy = false);
      _showMessage('$error');
    }
  }

  Future<void> _changeDisplayName(String name) async {
    final auth = _auth;
    if (auth == null) {
      _showMessage('Sesi akun tidak tersedia. Masuk ulang lalu coba lagi.');
      return;
    }
    try {
      final updated = await auth.updateDisplayName(name);
      if (!mounted) return;
      setState(() {});
      widget.onUserChanged?.call(updated);
      _showMessage('Nama tampilan diperbarui.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('$error');
    }
  }

  void _openPremiumSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileSettingsScreen(
          title: 'Premium',
          displayName: _name,
          isPro: _isPro,
          proUntil: _proUntil,
          onPlanChanged: _setPlan,
          onDisplayNameChanged: _changeDisplayName,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  static String _formatDate(DateTime date) {
    const months = [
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  static int _daysLeft(DateTime date) {
    final diff = date.difference(DateTime.now()).inHours;
    return diff <= 0 ? 0 : (diff / 24).ceil();
  }

  Widget _settingsMenu(BuildContext context) {
    const settings = [
      (Icons.play_circle_outline_rounded, 'Kualitas Video'),
      (Icons.download_outlined, 'Unduhan & Penyimpanan'),
      (Icons.notifications_none_rounded, 'Notifikasi'),
      (Icons.favorite_border_rounded, 'Subtitle & Bahasa'),
      (Icons.person_outline_rounded, 'Pengaturan Akun'),
    ];
    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        child: Column(children: [
          for (var i = 0; i < settings.length; i++) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(settings[i].$1,
                  color: const Color(0xFFB77CCB), size: 21),
              title: Text(settings[i].$2,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.chevron_right_rounded,
                  color: _muted, size: 20),
              minLeadingWidth: 20,
              visualDensity: const VisualDensity(vertical: -2),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfileSettingsScreen(
                    title: settings[i].$2,
                    displayName: _name,
                    isPro: _isPro,
                    proUntil: _proUntil,
                    onPlanChanged: _setPlan,
                    onDisplayNameChanged: _changeDisplayName,
                    onOpenDownloads: widget.onOpenDownloads,
                    onLogout: settings[i].$2 == 'Pengaturan Akun'
                        ? widget.onLogout
                        : null,
                  ),
                ),
              ),
            ),
            if (i < settings.length - 1)
              Divider(height: 1, color: Colors.white.withValues(alpha: .045)),
          ],
        ]),
      ),
    );
  }
}
